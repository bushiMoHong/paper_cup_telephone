use libp2p::{Multiaddr, PeerId};
use tokio::sync::oneshot;

use crate::api::p2p::message::GreetResponse;

pub(crate) enum Command {
    StartListening {
        addrs: Vec<Multiaddr>,
        resp: oneshot::Sender<Result<(), String>>,
    },
    StopListening {
        addrs: Vec<Multiaddr>,
        resp: oneshot::Sender<Result<(), String>>,
    },
    Dial {
        addr: Multiaddr,
        resp: oneshot::Sender<Result<(), String>>,
    },
    GetConnectedPeers {
        resp: oneshot::Sender<Result<Vec<String>, String>>,
    },
    Disconnect {
        addr: Multiaddr,
        resp: oneshot::Sender<Result<(), String>>,
    },
    DisconnectAll {
        resp: oneshot::Sender<Result<(), String>>,
    },
    Ping {
        peer: PeerId,
        resp: oneshot::Sender<Result<u64, String>>,
    },
    GetListenAddrs {
        resp: oneshot::Sender<Result<Vec<String>, String>>,
    },
    SendMessage {
        peer: PeerId,
        message: String,
        resp: oneshot::Sender<Result<GreetResponse, String>>,
    },
    ShareFile {
        peer: PeerId,
        file_path: String,
        chunk_size: u64,
        resp: oneshot::Sender<Result<(), String>>,  
    },
}
