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
use crate::api::create_file::DOWNLOAD_DIR;
use crate::api::p2p::message::{FileChunkRequest, FileChunkResponse, FileMetaRequest, FileMetaResponse, GreetRequest, GreetResponse};
use crate::p2p_impl::file_codec::FileChunkCodec;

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
        .with_swarm_config(|cfg| cfg.with_idle_connection_timeout(Duration::from_secs(30)))
        .build()
}

fn peer_id_from_addr(addr: &Multiaddr) -> Option<PeerId> {
    addr.iter().find_map(|protocol| match protocol {
        Protocol::P2p(peer_id) => Some(peer_id),
        _ => None,
    })
}

pub(crate) async fn run(
    mut swarm: Swarm<NodeBehaviour>,
    mut command_rx: mpsc::Receiver<Command>,
    message_tx: mpsc::Sender<GreetRequest>,
    event_tx: mpsc::Sender<String>,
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
                                        // 接收方：确认元信息，并开始主动拉取分块
                                        let response = FileMetaResponse { file_id: request.file_id.clone() };
                                        if let Err(e) = swarm.behaviour_mut().file_transfer.send_response(channel, response) {
                                            let _ = event_tx.try_send(format!("Failed to send file_meta response: {e:?}"));
                                        }

                                        let dir = PathBuf::from(DOWNLOAD_DIR);
                                        match download_manager.start(
                                            request.file_id.clone(),
                                            &request.file_name,
                                            peer,
                                            request.chunk_size,
                                            request.chunk_count,
                                            &dir,
                                        ).await {
                                            Ok(path) => {
                                                let _ = event_tx.try_send(format!("Receiving file {} -> {}", request.file_name, path.display()));
                                                let req = FileChunkRequest { file_id: request.file_id.clone(), chunk_index: 0 };
                                                swarm.behaviour_mut().file_chunk.send_request(&peer, req);
                                            }
                                            Err(e) => {
                                                let _ = event_tx.try_send(format!("Failed to create download file: {e}"));
                                            }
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
                                                // 最后一个分块已送出，释放并关闭发送方文件
                                                if is_last {
                                                    let _ = file_manager.unregister(&file_id);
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
                                                        let req = FileChunkRequest { file_id, chunk_index: next_index };
                                                        swarm.behaviour_mut().file_chunk.send_request(&peer, req);
                                                    }
                                                }
                                                Ok(None) => {
                                                    if let Some(state) = download_manager.finish(&file_id) {
                                                        let _ = event_tx.try_send(format!("Received file {}", state.path.display()));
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
                    Command::StopListening { addrs, resp } => {
                        let mut errors = Vec::new();
                        for addr in addrs {
                            if let Some((id, _)) = listener_ids.iter().find(|(_, a)| *a == addr) {
                                if !swarm.remove_listener(*id) {
                                    errors.push(format!("Failed to remove listener for {}", addr));
                                }
                            } else {
                                errors.push(format!("{} not found", addr));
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

                        let file_id = match file_manager.register(path, chunk_size).await {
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
                }
            }
            else => break,
        }
    }
}
