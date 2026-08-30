use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GreetRequest {
    pub message: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GreetResponse {
    pub response: String,
}

/// 文件元信息请求数据结构
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileMetaRequest {
    pub file_id: String,
    pub file_name: String,
    pub total_size: u64,
    pub chunk_size: u64,   // 2MB
    pub chunk_count: u64,
}

/// 文件元信息请求数据结构
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileMetaResponse {
    pub file_id: String,
}

/// 文件分块数据请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileChunkRequest {
    pub file_id: String,
    pub chunk_index: u64,
}

/// 文件分块数据请求
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileChunkResponse {
    pub file_id: String,
    pub chunk_index: u64,
    pub data: Vec<u8>,
    pub is_last: bool,
}