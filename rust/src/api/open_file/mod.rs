use std::path::Path;
use tokio::fs::File;

pub struct OpenedFileInfo {
    pub name: String,
    pub size: u64,
}

/// 尝试打开一个本地文件并返回其大小，用于验证选择器选出的路径能被 Rust 直接读取。
pub async fn open_file(path: String) -> Result<OpenedFileInfo, String> {
    let p = Path::new(&path);
    let name = p
        .file_name()
        .map(|s| s.to_string_lossy().to_string())
        .unwrap_or_default();

    let file = File::open(&path).await.map_err(|e| e.to_string())?;
    let meta = file.metadata().await.map_err(|e| e.to_string())?;

    Ok(OpenedFileInfo {
        name,
        size: meta.len(),
    })
}
