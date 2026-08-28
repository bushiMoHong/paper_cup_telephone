use libp2p::swarm::NetworkBehaviour;
use libp2p::{ping, request_response};

use crate::api::p2p::message::{FileMetaRequest, FileMetaResponse, GreetRequest, GreetResponse};
use crate::p2p_impl::file_codec::FileChunkCodec;

#[derive(NetworkBehaviour)]
pub(crate) struct NodeBehaviour {
    pub ping: ping::Behaviour,
    pub rpc: request_response::json::Behaviour<GreetRequest, GreetResponse>,
    pub file_transfer: request_response::json::Behaviour<FileMetaRequest, FileMetaResponse>,
    pub file_chunk: request_response::Behaviour<FileChunkCodec>,
}
