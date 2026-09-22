use futures::stream::StreamExt;
use libp2p::request_response::json;
use libp2p::swarm::derive_prelude::ListenerId;
use libp2p::swarm::SwarmEvent;
use libp2p::StreamProtocol;
use libp2p::{
    multiaddr::Protocol, noise, ping, request_response, tcp, yamux, Multiaddr, PeerId, Swarm,
};
use std::collections::HashMap;
use std::time::Duration;
use tokio::sync::{mpsc, oneshot};

use super::file_manager::{DownloadManager, FileManager};
use std::path::PathBuf;
use super::behaviour::{NodeBehaviour, NodeBehaviourEvent};
use super::command::Command;
use crate::api::p2p::message::{FileChunkRequest, FileChunkResponse, FileMetaRequest, FileMetaResponse, GreetRequest, GreetResponse};
use crate::api::p2p::node::{FileTransferRecord, PendingFileRequest, SaveTarget, TransferDirection, TransferProgress};
use crate::p2p_impl::file_codec::FileChunkCodec;
use crate::p2p_impl::file_manager::SaveTarget as FmSaveTarget;

pub(crate) fn build_swarm() -> Swarm<NodeBehaviour> {
    libp2p::SwarmBuilder::with_new_identity()
        .with_tokio()
        .with_tcp(
            tcp::Config::default(),
            noise::Config::new,
            yamux::Config::default,
        )
        .expect("Failed to build transport")
        .with_behaviour(|_key| {
            let ping = ping::Behaviour::new(
                ping::Config::new()
                    .with_interval(Duration::from_secs(1))
                    .with_timeout(Duration::from_secs(3)),
            );

            let protocol = StreamProtocol::new("/greet/1.0.0");
            let protocols = vec![(protocol, request_response::ProtocolSupport::Full)];
            let rpc = request_response::json::Behaviour::<GreetRequest, GreetResponse>::new(
                protocols,
                request_response::Config::default(),
            );
            
            let protocol_meta = StreamProtocol::new("/file-transfer/1.0.0/meta");
            let protocols_meta = vec![(protocol_meta, request_response::ProtocolSupport::Full)];
            let file_transfer = json::Behaviour::<FileMetaRequest, FileMetaResponse>::new(
                protocols_meta,
                request_response::Config::default(),
            );
            
            let protocols_chunk = vec![
                ("/file-transfer/1.0.0/chunk".to_string(), request_response::ProtocolSupport::Full)
            ];
            let file_chunk = request_response::Behaviour::<FileChunkCodec>::new(
                protocols_chunk,
                request_response::Config::default(),
            );

            NodeBehaviour { ping, rpc, file_transfer, file_chunk }
        })
        .expect("Failed to build behaviour")
        .with_swarm_config(|cfg| cfg.with_idle_connection_timeout(Duration::from_secs(300)))
        .build()
}

fn peer_id_from_addr(addr: &Multiaddr) -> Option<PeerId> {
    addr.iter().find_map(|protocol| match protocol {
        Protocol::P2p(peer_id) => Some(peer_id),
        _ => None,
    })
}

fn current_timestamp() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

/// 关闭一个未被消费的原始 fd（回填目标已过期等场景），避免泄漏。
fn close_raw_fd(fd: i32) {
    #[cfg(unix)]
    {
        use std::os::fd::FromRawFd;
        // SAFETY: 此时 fd 的唯一所有权在本函数，包装后立即 drop 关闭一次。
        drop(unsafe { std::fs::File::from_raw_fd(fd) });
    }
    #[cfg(not(unix))]
    {
        let _ = fd;
    }
}

/// 进度上报的最小间隔。
const PROGRESS_INTERVAL: Duration = Duration::from_millis(200);

/// 等待 Dart 回填落盘目标的最长时间。
const PENDING_TARGET_TTL: Duration = Duration::from_secs(60);
/// 过期 pending 目标的清理周期。
const PENDING_CLEANUP_INTERVAL: Duration = Duration::from_secs(30);

/// 收到文件元信息、等待 Dart 回填落盘目标期间暂存的元信息。
struct PendingTarget {
    peer: PeerId,
    file_name: String,
    chunk_size: u64,
    chunk_count: u64,
    total_size: u64,
    created_at: std::time::Instant,
}

pub(crate) async fn run(
    mut swarm: Swarm<NodeBehaviour>,
    mut command_rx: mpsc::Receiver<Command>,
    message_tx: mpsc::Sender<GreetRequest>,
    event_tx: mpsc::Sender<String>,
    file_event_tx: mpsc::Sender<FileTransferRecord>,
    progress_tx: mpsc::Sender<TransferProgress>,
    pending_tx: mpsc::Sender<PendingFileRequest>,
    download_dir: String,
) {
    let mut file_manager = FileManager::new();
    let mut download_manager = DownloadManager::new();
    let mut listener_ids: Vec<(ListenerId, Multiaddr)> = Vec::new();
    let mut addr_to_peer: HashMap<Multiaddr, PeerId> = HashMap::new();
    let mut pending: HashMap<
        request_response::OutboundRequestId,
        oneshot::Sender<Result<GreetResponse, String>>,
    > = HashMap::new();
    let mut pending_pings: HashMap<PeerId, oneshot::Sender<Result<u64, String>>> = HashMap::new();
    let mut pending_share: HashMap<request_response::OutboundRequestId, oneshot::Sender<Result<(), String>>> = HashMap::new();
    let mut pending_targets: HashMap<String, PendingTarget> = HashMap::new();
    let mut cleanup_interval = tokio::time::interval(PENDING_CLEANUP_INTERVAL);
    cleanup_interval.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Delay);

    let _ = event_tx.try_send("node started".to_string());

    loop {
        tokio::select! {
            Some(event) = swarm.next() => {
                match event {
                    SwarmEvent::NewListenAddr { listener_id, address, .. } => {
                        listener_ids.push((listener_id, address.clone()));
                        let _ = event_tx.try_send(format!("Listening on {address}"));
                    }
                    SwarmEvent::ListenerClosed { listener_id, .. } => {
                        listener_ids.retain(|(id, _)| *id != listener_id);
                    }
                    SwarmEvent::Dialing { peer_id, .. } => {
                        let _ = event_tx.try_send(format!("Dialing peer {peer_id:?}"));
                    }
                    SwarmEvent::ConnectionEstablished { peer_id, endpoint, established_in, .. } => {
                        let _ = event_tx.try_send(format!(
                            "Connected to {peer_id} via {endpoint:?} in {established_in:?}"
                        ));
                    }
                    SwarmEvent::OutgoingConnectionError { peer_id, error, .. } => {
                        let _ = event_tx.try_send(format!(
                            "Outgoing connection error for peer {peer_id:?}: {error:?}"
                        ));
                    }
                    SwarmEvent::IncomingConnection { send_back_addr, .. } => {
                        let _ = event_tx.try_send(format!("Incoming connection from {send_back_addr}"));
                    }
                    SwarmEvent::IncomingConnectionError { error, .. } => {
                        let _ = event_tx.try_send(format!("Incoming connection error: {error:?}"));
                    }
                    SwarmEvent::ListenerError { error, .. } => {
                        let _ = event_tx.try_send(format!("Listener error: {error:?}"));
                    }
                    SwarmEvent::ConnectionClosed { peer_id, cause, .. } => {
                        let _ = event_tx.try_send(format!("Disconnected from {peer_id}: {cause:?}"));
                        if let Some(tx) = pending_pings.remove(&peer_id) {
                            let _ = tx.send(Err("disconnected".to_string()));
                        }
                        // 对端断开：清理其尚未回填落盘目标的接收请求。
                        let stale: Vec<String> = pending_targets
                            .iter()
                            .filter(|(_, p)| p.peer == peer_id)
                            .map(|(id, _)| id.clone())
                            .collect();
                        for id in stale {
                            pending_targets.remove(&id);
                            let _ = event_tx
                                .try_send(format!("Pending target {id} dropped (peer disconnected)"));
                        }
                    }
                    SwarmEvent::Behaviour(NodeBehaviourEvent::Ping(event)) => {
                        let ping::Event { peer, result, .. } = event;
                        match result {
                            Ok(rtt) => {
                                let _ = event_tx.try_send(format!("Ping {peer} ok, rtt = {rtt:?}"));
                                if let Some(tx) = pending_pings.remove(&peer) {
                                    let _ = tx.send(Ok(rtt.as_millis() as u64));
                                }
                            }
                            Err(e) => {
                                let _ = event_tx.try_send(format!("Ping {peer} failed: {e}"));
                                if let Some(tx) = pending_pings.remove(&peer) {
                                    let _ = tx.send(Err(e.to_string()));
                                }
                            }
                        }
                    }
                    SwarmEvent::Behaviour(NodeBehaviourEvent::Rpc(event)) => {
                        match event {
                            request_response::Event::Message { peer: _, message, .. } => {
                                match message {
                                    request_response::Message::Request {
                                        request,
                                        channel,
                                        ..
                                    } => {
                                        let response = GreetResponse {
                                            response: format!("Hello, {}", request.message),
                                        };
                                        if let Err(e) = swarm.behaviour_mut().rpc.send_response(channel, response) {
                                            let _ = event_tx.try_send(format!("Failed to send response: {e:?}"));
                                        }
                                        let _ = message_tx.send(request).await;
                                    }
                                    request_response::Message::Response {
                                        request_id,
                                        response,
                                        ..
                                    } => {
                                        if let Some(tx) = pending.remove(&request_id) {
                                            let _ = tx.send(Ok(response));
                                        }
                                    }
                                }
                            }
                            _ => {}
                        }
                    }
                    SwarmEvent::Behaviour(NodeBehaviourEvent::FileTransfer(event)) => {
                        match event {
                            request_response::Event::Message { peer, message, .. } => {
                                match message {
                                    request_response::Message::Request { request, channel, .. } => {
                                        // 接收方：确认元信息，登记等待 Dart 回填落盘目标
                                        // （默认目录或 SAF fd），回填后才开始拉取分块。
                                        let response = FileMetaResponse { file_id: request.file_id.clone() };
                                        if let Err(e) = swarm.behaviour_mut().file_transfer.send_response(channel, response) {
                                            let _ = event_tx.try_send(format!("Failed to send file_meta response: {e:?}"));
                                        }

                                        pending_targets.insert(
                                            request.file_id.clone(),
                                            PendingTarget {
                                                peer,
                                                file_name: request.file_name.clone(),
                                                chunk_size: request.chunk_size,
                                                chunk_count: request.chunk_count,
                                                total_size: request.total_size,
                                                created_at: std::time::Instant::now(),
                                            },
                                        );
                                        let req = PendingFileRequest {
                                            file_id: request.file_id.clone(),
                                            file_name: request.file_name.clone(),
                                            total_size: request.total_size as i64,
                                            peer: peer.to_string(),
                                        };
                                        if pending_tx.try_send(req).is_err() {
                                            let _ = event_tx.try_send(format!(
                                                "WARN: pending target channel full for {}",
                                                request.file_id
                                            ));
                                        }
                                    }
                                    request_response::Message::Response { request_id, .. } => {
                                        if let Some(tx) = pending_share.remove(&request_id) {
                                            let _ = tx.send(Ok(()));
                                        }
                                    }
                                }
                            }
                            _ => {}
                        }
                    }
                    SwarmEvent::Behaviour(NodeBehaviourEvent::FileChunk(event)) => {
                        match event {
                            request_response::Event::Message { peer: _, message, .. } => {
                                match message {
                                    request_response::Message::Request { request, channel, .. } => {
                                        let file_id = request.file_id;
                                        let chunk_index = request.chunk_index;

                                        // 从文件管理器读取数据
                                        let result = file_manager.read_chunk(&file_id, chunk_index).await;
                                        match result {
                                            Ok(data) => {
                                                let is_last = file_manager
                                                    .get_info(&file_id)
                                                    .map(|info| chunk_index == info.chunk_count - 1)
                                                    .unwrap_or(false);
                                                let response = FileChunkResponse {
                                                    file_id: file_id.clone(),
                                                    chunk_index,
                                                    data,
                                                    is_last,
                                                };
                                                if let Err(e) = swarm.behaviour_mut().file_chunk.send_response(channel, response) {
                                                    let _ = event_tx.try_send(format!("Failed to send file_chunk response: {e:?}"));
                                                }
                                                // 节流上报发送进度
                                                if let Some(info) = file_manager.get_info(&file_id) {
                                                    let transferred = ((chunk_index + 1) * info.chunk_size).min(info.total_size);
                                                    if let Some((transferred, total, file_name)) =
                                                        file_manager.throttled_progress(&file_id, transferred, PROGRESS_INTERVAL)
                                                    {
                                                        let _ = progress_tx.try_send(TransferProgress {
                                                            file_id: file_id.clone(),
                                                            file_name,
                                                            transferred: transferred as i64,
                                                            total: total as i64,
                                                            direction: TransferDirection::Send,
                                                        });
                                                    }
                                                }
                                                // 最后一个分块已送出，释放并关闭发送方文件
                                                if is_last {
                                                    if let Some(info) = file_manager.unregister(&file_id) {
                                                        let record = FileTransferRecord {
                                                            file_id: file_id.clone(),
                                                            file_name: info.file_name,
                                                            size: info.total_size as i64,
                                                            peer: info.peer.to_string(),
                                                            timestamp: current_timestamp(),
                                                            direction: TransferDirection::Send,
                                                            local_path: info.path.display().to_string(),
                                                        };
                                                        if file_event_tx.try_send(record).is_err() {
                                                            let _ = event_tx.try_send("WARN: file event channel full, record dropped".to_string());
                                                        }
                                                    }
                                                    let _ = event_tx.try_send(format!("File transfer complete, closed {file_id}"));
                                                }
                                            }
                                            Err(e) => {
                                                let _ = event_tx.try_send(format!("Failed to read chunk: {e}"));
                                                // 可以忽略错误，或发送空数据，或断开连接；这里仅记录日志
                                            }
                                        }
                                    }
                                    request_response::Message::Response { response, .. } => {
                                        let file_id = response.file_id.clone();
                                        if download_manager.get(&file_id).is_some() {
                                            match download_manager.write_chunk(&file_id, response.chunk_index, &response.data).await {
                                                Ok(Some(next_index)) => {
                                                    let peer = download_manager.get(&file_id).map(|s| s.peer);
                                                    if let Some(peer) = peer {
                                                        let req = FileChunkRequest { file_id: file_id.clone(), chunk_index: next_index };
                                                        swarm.behaviour_mut().file_chunk.send_request(&peer, req);
                                                    }
                                                    // 节流上报接收进度
                                                    if let Some((transferred, total, file_name)) =
                                                        download_manager.throttled_progress(&file_id, PROGRESS_INTERVAL)
                                                    {
                                                        let _ = progress_tx.try_send(TransferProgress {
                                                            file_id: file_id.clone(),
                                                            file_name,
                                                            transferred: transferred as i64,
                                                            total: total as i64,
                                                            direction: TransferDirection::Receive,
                                                        });
                                                    }
                                                }
                                                Ok(None) => {
                                                    if let Some(state) = download_manager.finish(&file_id) {
                                                        let _ = event_tx.try_send(format!("Received file {}", state.path.display()));
                                                        let record = FileTransferRecord {
                                                            file_id: file_id.clone(),
                                                            file_name: state.file_name,
                                                            size: state.total_size as i64,
                                                            peer: state.peer.to_string(),
                                                            timestamp: current_timestamp(),
                                                            direction: TransferDirection::Receive,
                                                            local_path: state.path.display().to_string(),
                                                        };
                                                        if file_event_tx.try_send(record).is_err() {
                                                            let _ = event_tx.try_send("WARN: file event channel full, record dropped".to_string());
                                                        }
                                                    }
                                                }
                                                Err(e) => {
                                                    let _ = event_tx.try_send(format!("Failed to write chunk: {e}"));
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            _ => {}
                        }
                    }
                    _ => {}
                }
            }
            Some(cmd) = command_rx.recv() => {
                match cmd {
                    Command::StartListening { addrs, resp } => {
                        let mut errors = Vec::new();
                        for addr in addrs {
                            let _ = event_tx.try_send(format!("[listen] listen_on {addr}"));
                            if let Err(e) = swarm.listen_on(addr.clone()) {
                                errors.push(format!("{}: {}", addr, e));
                            }
                        }
                        if errors.is_empty() {
                            let _ = resp.send(Ok(()));
                        } else {
                            let _ = resp.send(Err(errors.join("; ")));
                        }
                    }
                    Command::StopListening { resp } => {
                        // 停止时不再按地址匹配（监听器实际地址可能与请求地址不一致），
                        // 直接挨个释放所有已注册的监听器。
                        let mut errors = Vec::new();
                        for (id, addr) in listener_ids.drain(..) {
                            let _ = event_tx.try_send(format!("[listen] remove_listener {addr}"));
                            if !swarm.remove_listener(id) {
                                errors.push(format!("Failed to remove listener for {addr}"));
                            }
                        }
                        if errors.is_empty() {
                            let _ = resp.send(Ok(()));
                        } else {
                            let _ = resp.send(Err(errors.join("; ")));
                        }
                    }
                    Command::Dial { addr, resp } => {
                        let _ = event_tx.try_send(format!("[dial] dialing {addr}"));
                        if let Some(peer_id) = peer_id_from_addr(&addr) {
                            addr_to_peer.insert(addr.clone(), peer_id);
                        }
                        let result = swarm.dial(addr).map_err(|e| format!("{:?}", e));
                        let _ = event_tx.try_send(format!("[dial] result: {result:?}"));
                        let _ = resp.send(result);
                    }
                    Command::GetConnectedPeers { resp } => {
                        let peers: Vec<String> = swarm
                            .connected_peers()
                            .map(|p| p.to_string())
                            .collect();
                        let _ = resp.send(Ok(peers));
                    }
                    Command::Disconnect { addr, resp } => {
                        let maybe_peer = if let Some(peer) = addr_to_peer.get(&addr) {
                            Some(*peer)
                        } else {
                            peer_id_from_addr(&addr)
                        };
                        match maybe_peer {
                            Some(peer_id) => {
                                if let Err(e) = swarm.disconnect_peer_id(peer_id) {
                                    let _ = resp.send(Err(format!("{:?}", e)));
                                } else {
                                    let _ = resp.send(Ok(()));
                                }
                            }
                            None => {
                                let _ = resp.send(Err("Cannot determine PeerId from address".to_string()));
                            }
                        }
                    }
                    Command::DisconnectAll { resp } => {
                        let peers: Vec<PeerId> = swarm.connected_peers().copied().collect();
                        let mut errors = Vec::new();
                        for peer in peers {
                            if let Err(e) = swarm.disconnect_peer_id(peer) {
                                errors.push(format!("{}: {:?}", peer, e));
                            }
                        }
                        if errors.is_empty() {
                            let _ = resp.send(Ok(()));
                        } else {
                            let _ = resp.send(Err(errors.join("; ")));
                        }
                    }
                    Command::Ping { peer, resp } => {
                        if swarm.is_connected(&peer) {
                            pending_pings.insert(peer, resp);
                        } else {
                            let _ = resp.send(Err("not connected".to_string()));
                        }
                    }
                    Command::GetListenAddrs { resp } => {
                        let addrs: Vec<String> = swarm.listeners().map(|a| a.to_string()).collect();
                        let _ = resp.send(Ok(addrs));
                    }
                    Command::SendMessage { peer, message, resp } => {
                        let request = GreetRequest { message };
                        let request_id = swarm.behaviour_mut().rpc.send_request(&peer, request);
                        pending.insert(request_id, resp);
                    }
                    Command::ShareFile { peer, file_path, chunk_size, resp } => {
                        let path = PathBuf::from(file_path);
                        let file_name = path
                            .file_name()
                            .map(|s| s.to_string_lossy().to_string())
                            .unwrap_or_else(|| "unnamed".to_string());

                        let file_id = match file_manager.register(path, file_name.clone(), peer.clone(), chunk_size).await {
                            Ok(id) => id,
                            Err(e) => {
                                let _ = resp.send(Err(e.to_string()));
                                continue;
                            }
                        };
                        let info = match file_manager.get_info(&file_id) {
                            Some(info) => info.clone(),
                            None => {
                                let _ = resp.send(Err("file not found after registration".to_string()));
                                continue;
                            }
                        };
                        let _ = progress_tx.try_send(TransferProgress {
                            file_id: file_id.clone(),
                            file_name: file_name.clone(),
                            transferred: 0,
                            total: info.total_size as i64,
                            direction: TransferDirection::Send,
                        });

                        let request = FileMetaRequest {
                            file_id,
                            file_name,
                            total_size: info.total_size,
                            chunk_size: info.chunk_size,
                            chunk_count: info.chunk_count,
                        };
                        let request_id = swarm.behaviour_mut().file_transfer.send_request(&peer, request);
                        pending_share.insert(request_id, resp);
                    }
                    Command::SetFileTarget { file_id, target, resp } => {
                        let Some(pending) = pending_targets.remove(&file_id) else {
                            // 回填目标已超时清理或从未登记：关闭迟到的 fd，避免泄漏。
                            if let SaveTarget::Fd { fd, .. } = target {
                                close_raw_fd(fd);
                            }
                            let _ = resp.send(Err(format!("no pending file target for {file_id}")));
                            continue;
                        };
                        let fm_target = match target {
                            SaveTarget::Default => {
                                FmSaveTarget::DefaultDir(PathBuf::from(&download_dir))
                            }
                            SaveTarget::Fd { fd, display_path } => {
                                #[cfg(unix)]
                                {
                                    FmSaveTarget::Fd {
                                        raw_fd: fd,
                                        display_path,
                                    }
                                }
                                #[cfg(not(unix))]
                                {
                                    // Dart 只会在安卓上回填 Fd，桌面端理论不可达。
                                    close_raw_fd(fd);
                                    FmSaveTarget::DefaultDir(PathBuf::from(&download_dir))
                                }
                            }
                            SaveTarget::Fail => {
                                let _ = event_tx
                                    .try_send(format!("Save target for {file_id} rejected by Dart"));
                                let _ = resp.send(Ok(()));
                                continue;
                            }
                        };
                        match download_manager.start(
                            file_id.clone(),
                            &pending.file_name,
                            pending.peer,
                            pending.chunk_size,
                            pending.chunk_count,
                            pending.total_size,
                            fm_target,
                        )
                        .await
                        {
                            Ok(path) => {
                                let _ = event_tx.try_send(format!(
                                    "Receiving file {} -> {}",
                                    pending.file_name,
                                    path.display()
                                ));
                                let _ = progress_tx.try_send(TransferProgress {
                                    file_id: file_id.clone(),
                                    file_name: pending.file_name.clone(),
                                    transferred: 0,
                                    total: pending.total_size as i64,
                                    direction: TransferDirection::Receive,
                                });
                                let req = FileChunkRequest { file_id: file_id.clone(), chunk_index: 0 };
                                swarm.behaviour_mut().file_chunk.send_request(&pending.peer, req);
                                let _ = resp.send(Ok(()));
                            }
                            Err(e) => {
                                let _ = event_tx.try_send(format!("Failed to create download file: {e}"));
                                let _ = resp.send(Err(e.to_string()));
                            }
                        }
                    }
                }
            }
            _ = cleanup_interval.tick() => {
                // 清理超时未回填的 pending 目标（Dart 侧失联等情况兜底）。
                let now = std::time::Instant::now();
                pending_targets.retain(|file_id, p| {
                    if now.duration_since(p.created_at) > PENDING_TARGET_TTL {
                        let _ = event_tx
                            .try_send(format!("Pending target {file_id} timed out, dropped"));
                        false
                    } else {
                        true
                    }
                });
            }
            else => break,
        }
    }
}
