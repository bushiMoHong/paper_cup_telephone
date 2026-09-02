use libp2p::{Multiaddr, PeerId};
use once_cell::sync::Lazy;
use tokio::runtime::Runtime;
use tokio::sync::{mpsc, oneshot, Mutex};

use super::message::{GreetRequest, GreetResponse};
use crate::p2p_impl::command::Command;
use crate::p2p_impl::swarm::{build_swarm, run};

static RUNTIME: Lazy<Runtime> = Lazy::new(|| {
    tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()
        .expect("Failed to create Tokio runtime")
});

/// 文件传输方向
#[derive(Debug, Clone)]
pub enum TransferDirection {
    Send,
    Receive,
}

/// 文件传输完成记录：传输结束后由 swarm 发送给 Dart 落库。
#[derive(Debug, Clone)]
pub struct FileTransferRecord {
    pub file_id: String,
    pub file_name: String,
    pub size: i64,
    pub peer: String,
    pub timestamp: i64,
    pub direction: TransferDirection,
    pub local_path: String,
}

/// 文件传输进度（节流上报，字节数为绝对值）：由 swarm 在传输过程中发送给 Dart 展示。
#[derive(Debug, Clone)]
pub struct TransferProgress {
    pub file_id: String,
    pub file_name: String,
    pub transferred: i64,
    pub total: i64,
    pub direction: TransferDirection,
}

#[flutter_rust_bridge::frb(opaque)]
pub struct P2pNode {
    command_tx: mpsc::Sender<Command>,
    message_rx: Mutex<mpsc::Receiver<GreetRequest>>,
    event_rx: Mutex<mpsc::Receiver<String>>,
    file_event_rx: Mutex<mpsc::Receiver<FileTransferRecord>>,
    progress_rx: Mutex<mpsc::Receiver<TransferProgress>>,
    local_peer_id: PeerId,
}

impl P2pNode {
    #[flutter_rust_bridge::frb(sync)]
    pub fn start() -> P2pNode {
        let (command_tx, command_rx) = mpsc::channel(64);
        let (message_tx, message_rx) = mpsc::channel(64);
        let (event_tx, event_rx) = mpsc::channel(256);
        let (file_event_tx, file_event_rx) = mpsc::channel(64);
        let (progress_tx, progress_rx) = mpsc::channel(256);

        let swarm = build_swarm();
        let local_peer_id = *swarm.local_peer_id();

        RUNTIME.spawn(run(
            swarm,
            command_rx,
            message_tx,
            event_tx,
            file_event_tx,
            progress_tx,
        ));

        Self {
            command_tx,
            message_rx: Mutex::new(message_rx),
            event_rx: Mutex::new(event_rx),
            file_event_rx: Mutex::new(file_event_rx),
            progress_rx: Mutex::new(progress_rx),
            local_peer_id,
        }
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn peer_id(&self) -> String {
        self.local_peer_id.to_string()
    }

    pub async fn start_listening(&self, addrs: Vec<String>) -> Result<(), String> {
        let addrs = addrs
            .iter()
            .map(|a| parse_multiaddr(a))
            .collect::<Result<Vec<Multiaddr>, String>>()?;
        self.request(|resp| Command::StartListening { addrs, resp }).await
    }

    pub async fn stop_listening(&self, addrs: Vec<String>) -> Result<(), String> {
        let addrs = addrs
            .iter()
            .map(|a| parse_multiaddr(a))
            .collect::<Result<Vec<Multiaddr>, String>>()?;
        self.request(|resp| Command::StopListening { addrs, resp }).await
    }

    pub async fn dial(&self, addr: String) -> Result<(), String> {
        let addr = parse_multiaddr(&addr)?;
        self.request(|resp| Command::Dial { addr, resp }).await
    }

    pub async fn connected_peers(&self) -> Result<Vec<String>, String> {
        self.request(|resp| Command::GetConnectedPeers { resp }).await
    }

    pub async fn disconnect(&self, addr: String) -> Result<(), String> {
        let addr = parse_multiaddr(&addr)?;
        self.request(|resp| Command::Disconnect { addr, resp }).await
    }

    pub async fn disconnect_all(&self) -> Result<(), String> {
        self.request(|resp| Command::DisconnectAll { resp }).await
    }

    pub async fn send_message(&self, peer: String, message: String) -> Result<GreetResponse, String> {
        let peer = parse_peer_id(&peer)?;
        self.request(|resp| Command::SendMessage { peer, message, resp }).await
    }

    pub async fn ping(&self, peer: String) -> Result<u64, String> {
        let peer = parse_peer_id(&peer)?;
        tokio::time::timeout(
            std::time::Duration::from_secs(6),
            self.request(|resp| Command::Ping { peer, resp }),
        )
            .await.unwrap_or_else(|_| Err("ping timeout".to_string()))
    }

    pub async fn listen_addrs(&self) -> Result<Vec<String>, String> {
        self.request(|resp| Command::GetListenAddrs { resp }).await
    }

    pub async fn next_message(&self) -> Option<GreetRequest> {
        self.message_rx.lock().await.recv().await
    }

    pub async fn next_event(&self) -> Option<String> {
        self.event_rx.lock().await.recv().await
    }

    pub async fn next_file_event(&self) -> Option<FileTransferRecord> {
        self.file_event_rx.lock().await.recv().await
    }

    pub async fn next_transfer_progress(&self) -> Option<TransferProgress> {
        self.progress_rx.lock().await.recv().await
    }

    async fn request<T>(
        &self,
        build: impl FnOnce(oneshot::Sender<Result<T, String>>) -> Command,
    ) -> Result<T, String> {
        let (tx, rx) = oneshot::channel();
        self.command_tx
            .send(build(tx))
            .await
            .map_err(|_| "node stopped".to_string())?;
        rx.await.map_err(|_| "node stopped".to_string())?
    }
    
    pub async fn share_file(&self, file_path: String, chunk_size: u64, peer: String) -> Result<(), String> {
        let peer = parse_peer_id(&peer)?;
        self.request(|resp| Command::ShareFile { peer, file_path, chunk_size, resp }).await
    }
}

fn parse_multiaddr(s: &str) -> Result<Multiaddr, String> {
    s.parse()
        .map_err(|e| format!("invalid multiaddr '{}': {}", s, e))
}

fn parse_peer_id(s: &str) -> Result<PeerId, String> {
    s.parse()
        .map_err(|e| format!("invalid peer id '{}': {}", s, e))
}
