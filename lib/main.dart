import 'package:flutter/material.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/pages/home_page.dart';
import 'package:paper_cup_telephone/src/rust/frb_generated.dart';

Future<void> main() async {
  await RustLib.init();
  AppState.instance.node; // 启动 p2p 节点
  AppState.instance.startEventLogging(); // 打印 p2p 连接事件日志
  AppState.instance.startFileEventLogging(); // 文件传输完成记录落库
  AppState.instance.startTransferProgressLogging(); // 实时传输进度
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '纸杯电话',
      home: const HomePage(),
    );
  }
}
