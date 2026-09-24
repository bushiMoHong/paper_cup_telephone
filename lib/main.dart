import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/pages/home_page.dart';
import 'package:paper_cup_telephone/src/rust/frb_generated.dart';
import 'package:paper_cup_telephone/utils/save_location.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized(); // runApp 前调用 MethodChannel 需要

  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await RustLib.init();
  await initSaveLocation(); // 恢复自定义保存目录
  await AppState.instance.init(); // 解析下载目录 → 启动 p2p 节点
  AppState.instance.startEventLogging(); // 打印 p2p 连接事件日志
  AppState.instance.startFileEventLogging(); // 文件传输完成记录落库
  AppState.instance.startTransferProgressLogging(); // 实时传输进度
  AppState.instance.startPendingFileLogging(); // 待接收文件的保存目标回填
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(title: '纸杯电话', home: const HomePage());
  }
}
