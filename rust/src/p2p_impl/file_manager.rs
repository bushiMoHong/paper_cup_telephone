use std::collections::HashMap;
use std::path::PathBuf;
use std::time::{Duration, Instant};
use tokio::fs::File;
use tokio::io::{AsyncReadExt, AsyncSeekExt, AsyncWriteExt, SeekFrom};
use std::io;
use std::sync::Arc;
use tokio::sync::Mutex;
use uuid::Uuid;

use libp2p::PeerId;

/// 文件元信息
#[derive(Debug, Clone)]
pub struct FileInfo {
	pub file: Arc<Mutex<File>>,
	pub total_size: u64,
	pub chunk_size: u64,
	pub chunk_count: u64,
	pub file_name: String,
	pub peer: PeerId,
	pub path: PathBuf,
	pub last_progress_emit: Instant,
}

/// 文件管理器：维护 file_id → 文件信息
#[derive(Default)]
pub struct FileManager {
	files: HashMap<String, FileInfo>,
}

impl FileManager {
	pub fn new() -> Self {
		Self::default()
	}
	
	/// 注册文件，计算大小和分块数
	pub async fn register(&mut self, path: PathBuf, file_name: String, peer: PeerId, chunk_size: u64) -> io::Result<String> {
		let metadata = tokio::fs::metadata(&path).await?;
		if !metadata.is_file() {
			return Err(io::Error::new(io::ErrorKind::InvalidInput, "not a file"));
		}
		let total_size = metadata.len();
		let chunk_count = (total_size + chunk_size as u64 - 1) / chunk_size as u64;

		// 打开文件，准备后续分块读取
		let file = File::open(&path).await?;
		let file_handle = Arc::new(Mutex::new(file));

		let file_id = Uuid::new_v4().to_string();
		self.files.insert(
			file_id.clone(),
			FileInfo {
				file: file_handle,
				total_size,
				chunk_size,
				chunk_count,
				file_name,
				peer,
				path,
				last_progress_emit: Instant::now(),
			},
		);
		Ok(file_id)
	}
	
	/// 获取文件信息
	pub fn get_info(&self, file_id: &str) -> Option<&FileInfo> {
		self.files.get(file_id)
	}
	
	/// 读取指定块的数据（异步）
	pub async fn read_chunk(&self, file_id: &str, chunk_index: u64) -> io::Result<Vec<u8>> {
		let info = self
			.files
			.get(file_id)
			.ok_or_else(|| io::Error::new(io::ErrorKind::NotFound, "file_id not found"))?;
		
		if chunk_index >= info.chunk_count {
			return Err(io::Error::new(
				io::ErrorKind::InvalidInput,
				"chunk index out of range",
			));
		}
		
		let offset = chunk_index * info.chunk_size;
		let len = std::cmp::min(info.chunk_size, info.total_size - offset) as usize;
		
		// 获取文件锁，进行读取
		let mut file = info.file.lock().await;
		file.seek(SeekFrom::Start(offset)).await?;
		let mut buf = vec![0u8; len];
		file.read_exact(&mut buf).await?;
		Ok(buf)
	}

	/// 传输完成后移除文件，释放句柄（关闭文件）。
	pub fn unregister(&mut self, file_id: &str) -> Option<FileInfo> {
		self.files.remove(file_id)
	}

	/// 节流进度查询：距上次上报不足 interval 则返回 None；否则更新时间戳，
	/// 返回 (transferred, total, file_name)。
	pub fn throttled_progress(
		&mut self,
		file_id: &str,
		transferred: u64,
		interval: Duration,
	) -> Option<(u64, u64, String)> {
		let info = self.files.get_mut(file_id)?;
		let now = Instant::now();
		if now - info.last_progress_emit < interval {
			return None;
		}
		info.last_progress_emit = now;
		Some((transferred.min(info.total_size), info.total_size, info.file_name.clone()))
	}
}

/// 接收方落盘目标。
pub enum SaveTarget {
    /// 目录 + 原文件名（create_dir_all + 覆盖创建）。
    DefaultDir(PathBuf),
    /// SAF 已创建的文档 fd：所有权移交本管理器，写入结束随 DownloadState drop 关闭；
    /// display_path（content:// URI）仅用于完成记录展示。
    #[cfg(unix)]
    Fd {
        raw_fd: i32,
        display_path: String,
    },
}

/// 接收方下载状态
pub struct DownloadState {
	pub file: File,
	pub peer: PeerId,
	pub chunk_size: u64,
	pub chunk_count: u64,
	pub total_size: u64,
	pub file_name: String,
	pub next_index: u64,
	pub path: PathBuf,
	pub last_progress_emit: Instant,
}

/// 接收方下载管理器：维护 file_id → 正在接收的文件
#[derive(Default)]
pub struct DownloadManager {
	downloads: HashMap<String, DownloadState>,
}

impl DownloadManager {
	pub fn new() -> Self {
		Self::default()
	}

	/// 新建下载任务并创建本地文件，返回落盘路径（Fd 目标返回 display_path 供记录展示）。
	pub async fn start(
		&mut self,
		file_id: String,
		file_name: &str,
		peer: PeerId,
		chunk_size: u64,
		chunk_count: u64,
		total_size: u64,
		target: SaveTarget,
	) -> io::Result<PathBuf> {
		let (file, path) = match target {
			SaveTarget::DefaultDir(dir) => {
				tokio::fs::create_dir_all(&dir).await?;
				let path = dir.join(file_name);
				let file = File::create(&path).await?;
				(file, path)
			}
			#[cfg(unix)]
			SaveTarget::Fd {
				raw_fd,
				display_path,
			} => {
				use std::os::fd::FromRawFd;
				// SAFETY: fd 由本进程经 ParcelFileDescriptor.detachFd() 获得，所有权随
				// 本次包装移交 File，之后由 DownloadState 的 drop 关闭一次，无二次释放。
				let std_file = unsafe { std::fs::File::from_raw_fd(raw_fd) };
				let file = File::from_std(std_file);
				(file, PathBuf::from(display_path))
			}
		};
		self.downloads.insert(
			file_id,
			DownloadState {
				file,
				peer,
				chunk_size,
				chunk_count,
				total_size,
				file_name: file_name.to_string(),
				next_index: 0,
				path: path.clone(),
				last_progress_emit: Instant::now(),
			},
		);
		Ok(path)
	}

	pub fn get(&self, file_id: &str) -> Option<&DownloadState> {
		self.downloads.get(file_id)
	}

	/// 写入指定分块，返回下一个待请求的分块索引；若已完成则返回 None。
	pub async fn write_chunk(
		&mut self,
		file_id: &str,
		chunk_index: u64,
		data: &[u8],
	) -> io::Result<Option<u64>> {
		let state = self
			.downloads
			.get_mut(file_id)
			.ok_or_else(|| io::Error::new(io::ErrorKind::NotFound, "download not found"))?;

		let offset = chunk_index * state.chunk_size;
		state.file.seek(SeekFrom::Start(offset)).await?;
		state.file.write_all(data).await?;

		state.next_index = chunk_index + 1;
		if state.next_index >= state.chunk_count {
			state.file.flush().await?;
			Ok(None)
		} else {
			Ok(Some(state.next_index))
		}
	}

	pub fn finish(&mut self, file_id: &str) -> Option<DownloadState> {
		self.downloads.remove(file_id)
	}

	/// 节流进度查询：距上次上报不足 interval 则返回 None；否则更新时间戳，
	/// 返回 (transferred, total, file_name)。
	pub fn throttled_progress(
		&mut self,
		file_id: &str,
		interval: Duration,
	) -> Option<(u64, u64, String)> {
		let state = self.downloads.get_mut(file_id)?;
		let now = Instant::now();
		if now - state.last_progress_emit < interval {
			return None;
		}
		state.last_progress_emit = now;
		let transferred = (state.next_index * state.chunk_size).min(state.total_size);
		Some((transferred, state.total_size, state.file_name.clone()))
	}
}