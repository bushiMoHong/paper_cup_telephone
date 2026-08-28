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

use super::behaviour::{NodeBehaviour, NodeBehaviourEvent};
use super::command::Command;
use crate::api::p2p::message::{FileMetaRequest, FileMetaResponse, GreetRequest, GreetResponse};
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
    let mut listener_ids: Vec<(ListenerId, Multiaddr)> = Vec::new();
    let mut addr_to_peer: HashMap<Multiaddr, PeerId> = HashMap::new();
    let mut pending: HashMap<
        request_response::OutboundRequestId,
        oneshot::Sender<Result<GreetResponse, String>>,
    > = HashMap::new();
    let mut pending_pings: HashMap<PeerId, oneshot::Sender<Result<u64, String>>> = HashMap::new();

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
                    Command::SendMessage { peer, message, resp } => {
                        let request = GreetRequest { message };
                        let request_id = swarm.behaviour_mut().rpc.send_request(&peer, request);
                        pending.insert(request_id, resp);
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
                }
            }
            else => break,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::super::behaviour::NodeBehaviourEvent;
    use super::build_swarm;
    use futures::stream::StreamExt;
    use libp2p::ping;
    use libp2p::swarm::SwarmEvent;
    use libp2p::Multiaddr;
    use std::time::Duration;
    
    #[tokio::test]
    async fn try_bind_ipv6_unspecified_raw() {
        let addr = "[::]:1145";
        match tokio::net::TcpListener::bind(addr).await {
            Ok(l) => println!("[raw bind] SUCCESS on {addr}, local_addr = {:?}", l.local_addr()),
            Err(e) => println!("[raw bind] FAILED on {addr}: {e}"),
        }
    }

    #[tokio::test]
    async fn try_listen_on_ipv6_unspecified() {
        let mut swarm = build_swarm();
        let addr: Multiaddr = "/ip6/::/tcp/1145".parse().unwrap();
        match swarm.listen_on(addr) {
            Ok(id) => println!("[listen_on] registered listener id = {id:?}"),
            Err(e) => {
                println!("[listen_on] immediate error: {e:?}");
                return;
            }
        }
        let deadline = tokio::time::Instant::now() + Duration::from_secs(3);
        while tokio::time::Instant::now() < deadline {
            tokio::select! {
                event = swarm.next() => match event {
                    Some(e) => println!("[swarm event] {e:?}"),
                    None => {
                        println!("[swarm event] stream ended");
                        break;
                    }
                },
                _ = tokio::time::sleep(Duration::from_millis(100)) => {}
            }
        }
        println!("[listen_on] finished polling");
    }

    #[tokio::test]
    async fn two_swarms_connect() {
        let mut a = build_swarm();
        let mut b = build_swarm();
        let a_peer = *a.local_peer_id();
        let b_peer = *b.local_peer_id();

        // A 监听 loopback 的临时端口，拿到真实地址
        a.listen_on("/ip6/::1/tcp/0".parse().unwrap())
            .expect("listen on ::1");
        let a_addr: Multiaddr = loop {
            match a.next().await {
                Some(SwarmEvent::NewListenAddr { address, .. }) => break address,
                Some(_) => continue,
                None => panic!("A stream ended before listening"),
            }
        };
        println!("[two_swarms] A listening on {}", a_addr);

        // B 拨号 A
        b.dial(a_addr.clone()).expect("dial");

        let mut a_connected: Option<libp2p::PeerId> = None;
        let mut b_connected: Option<libp2p::PeerId> = None;
        let deadline = tokio::time::Instant::now() + Duration::from_secs(10);

        while (a_connected.is_none() || b_connected.is_none())
            && tokio::time::Instant::now() < deadline
        {
            tokio::select! {
                event = a.next() => match event {
                    Some(SwarmEvent::ConnectionEstablished { peer_id, .. }) => a_connected = Some(peer_id),
                    Some(_) => {}
                    None => break,
                },
                event = b.next() => match event {
                    Some(SwarmEvent::ConnectionEstablished { peer_id, .. }) => b_connected = Some(peer_id),
                    Some(_) => {}
                    None => break,
                },
                _ = tokio::time::sleep(Duration::from_millis(100)) => {}
            }
        }

        println!(
            "[two_swarms] A(={a_peer}) connected_to={:?}, B(={b_peer}) connected_to={:?}",
            a_connected, b_connected
        );

        assert_eq!(a_connected, Some(b_peer), "A should connect to B's peer id");
        assert_eq!(b_connected, Some(a_peer), "B should connect to A's peer id");
    }

    #[tokio::test]
    async fn two_swarms_ping() {
        let mut a = build_swarm();
        let mut b = build_swarm();

        a.listen_on("/ip6/::1/tcp/0".parse().unwrap())
            .expect("listen on ::1");
        let a_addr: Multiaddr = loop {
            match a.next().await {
                Some(SwarmEvent::NewListenAddr { address, .. }) => break address,
                Some(_) => continue,
                None => panic!("A stream ended before listening"),
            }
        };
        b.dial(a_addr).expect("dial");

        let mut ping_ok = false;
        let deadline = tokio::time::Instant::now() + Duration::from_secs(10);
        while tokio::time::Instant::now() < deadline && !ping_ok {
            tokio::select! {
                event = a.next() => {
                    if let Some(SwarmEvent::Behaviour(NodeBehaviourEvent::Ping(ping::Event { result: Ok(rtt), .. }))) = event {
                        println!("[two_swarms_ping] ping ok, rtt = {:?}", rtt);
                        ping_ok = true;
                    }
                },
                event = b.next() => {
                    if let Some(SwarmEvent::Behaviour(NodeBehaviourEvent::Ping(ping::Event { result: Ok(rtt), .. }))) = event {
                        println!("[two_swarms_ping] ping ok, rtt = {:?}", rtt);
                        ping_ok = true;
                    }
                },
                _ = tokio::time::sleep(Duration::from_millis(100)) => {}
            }
        }

        assert!(ping_ok, "no successful ping observed within 10s");
    }
}
