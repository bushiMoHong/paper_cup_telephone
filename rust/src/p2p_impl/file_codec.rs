// file_codec.rs
use async_trait::async_trait;
use libp2p::request_response::Codec;
use std::io;
use futures::{AsyncReadExt, AsyncWriteExt};
use crate::api::p2p::message::{FileChunkRequest, FileChunkResponse};

/// 自定义文件块编解码器：请求使用简单的二进制格式，响应直接传输文件数据。
#[derive(Default, Clone)]
pub struct FileChunkCodec;

#[async_trait]
impl Codec for FileChunkCodec {
	type Protocol = String;
	type Request = FileChunkRequest;
	type Response = FileChunkResponse;
	
	async fn read_request<T>(
		&mut self,
		_protocol: &Self::Protocol,
		io: &mut T,
	) -> io::Result<Self::Request>
	where
		T: futures::AsyncRead + Unpin + Send,
	{
		// 读取请求：先读 file_id 长度（u16），再读 file_id 字符串，再读 chunk_index（u64 大端）
		let mut len_buf = [0u8; 2];
		io.read_exact(&mut len_buf).await?;
		let len = u16::from_be_bytes(len_buf) as usize;
		
		let mut file_id_bytes = vec![0u8; len];
		io.read_exact(&mut file_id_bytes).await?;
		let file_id = String::from_utf8(file_id_bytes)
			.map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?;
		
		let mut index_buf = [0u8; 8];
		io.read_exact(&mut index_buf).await?;
		let chunk_index = u64::from_be_bytes(index_buf);
		
		Ok(FileChunkRequest { file_id, chunk_index })
	}
	
	async fn read_response<T>(
		&mut self,
		_protocol: &Self::Protocol,
		io: &mut T,
	) -> io::Result<Self::Response>
	where
		T: futures::AsyncRead + Unpin + Send,
	{
		// 1. 读取 file_id
		let mut len_buf = [0u8; 2];
		io.read_exact(&mut len_buf).await?;
		let len = u16::from_be_bytes(len_buf) as usize;
		let mut file_id_bytes = vec![0u8; len];
		io.read_exact(&mut file_id_bytes).await?;
		let file_id = String::from_utf8(file_id_bytes)
			.map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?;
		
		// 2. 读取 chunk_index
		let mut index_buf = [0u8; 8];
		io.read_exact(&mut index_buf).await?;
		let chunk_index = u64::from_be_bytes(index_buf);
		
		// 3. 读取 is_last
		let mut last_buf = [0u8; 1];
		io.read_exact(&mut last_buf).await?;
		let is_last = last_buf[0] != 0;
		
		// 4. 读取 data（长度 + 数据）
		let mut data_len_buf = [0u8; 4];
		io.read_exact(&mut data_len_buf).await?;
		let data_len = u32::from_be_bytes(data_len_buf) as usize;
		let mut data = vec![0u8; data_len];
		io.read_exact(&mut data).await?;
		
		Ok(FileChunkResponse {
			file_id,
			chunk_index,
			data,
			is_last,
		})
	}
	
	async fn write_request<T>(
		&mut self,
		_protocol: &Self::Protocol,
		io: &mut T,
		req: Self::Request,
	) -> io::Result<()>
	where
		T: futures::AsyncWrite + Unpin + Send,
	{
		// 写入 file_id 长度（2字节） + file_id 字节 + chunk_index（8字节）
		let file_id_bytes = req.file_id.into_bytes();
		if file_id_bytes.len() > u16::MAX as usize {
			return Err(io::Error::new(io::ErrorKind::InvalidInput, "file_id too long"));
		}
		let len = (file_id_bytes.len() as u16).to_be_bytes();
		io.write_all(&len).await?;
		io.write_all(&file_id_bytes).await?;
		io.write_all(&req.chunk_index.to_be_bytes()).await?;
		Ok(())
	}
	
	async fn write_response<T>(
		&mut self,
		_protocol: &Self::Protocol,
		io: &mut T,
		resp: Self::Response,
	) -> io::Result<()>
	where
		T: futures::AsyncWrite + Unpin + Send,
	{
		// 1. 写入 file_id（长度 + 字节）
		let file_id_bytes = resp.file_id.into_bytes();
		if file_id_bytes.len() > u16::MAX as usize {
			return Err(io::Error::new(
				io::ErrorKind::InvalidInput,
				"file_id too long",
			));
		}
		io.write_all(&(file_id_bytes.len() as u16).to_be_bytes()).await?;
		io.write_all(&file_id_bytes).await?;
		
		// 2. 写入 chunk_index
		io.write_all(&resp.chunk_index.to_be_bytes()).await?;
		
		// 3. 写入 is_last (1 byte)
		io.write_all(&[resp.is_last as u8]).await?;
		
		// 4. 写入 data（长度 + 数据）
		let data = resp.data;
		io.write_all(&(data.len() as u32).to_be_bytes()).await?;
		io.write_all(&data).await?;
		
		Ok(())
	}
}