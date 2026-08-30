sealed class SelectedItem {
  final int size;
  const SelectedItem(this.size);
}

class FileItem extends SelectedItem {
  final String name;
  final String path;
  FileItem({required this.name, required this.path, required int size}) : super(size);
}

class MediaItem extends SelectedItem {
  final String name;
  final String path;
  MediaItem({required this.name, required this.path, required int size}) : super(size);
}

class TextItem extends SelectedItem {
  final String message;
  TextItem({required this.message, required int size}) : super(size);
}