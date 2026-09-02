use std::path::PathBuf;
use tokio::fs::{create_dir_all, remove_file, File};
use tokio::io::AsyncWriteExt;

pub const DOWNLOAD_DIR: &str = "/storage/Users/currentUser/Download/com.bushimohong.paper_cup_telephone";

pub async fn test_file() -> Result<(), String> {
    let dir = PathBuf::from(DOWNLOAD_DIR);
    create_dir_all(&dir).await.map_err(|e| e.to_string())?;

    let path = dir.join("test.txt");
    let mut file = File::create(&path).await.map_err(|e| e.to_string())?;
    file.write_all(b"test").await.map_err(|e| e.to_string())?;
    file.flush().await.map_err(|e| e.to_string())?;
    drop(file);

    remove_file(&path).await.map_err(|e| e.to_string())?;
    
    Ok(())
}
