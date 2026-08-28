import 'dart:io' show Platform;

import 'package:paper_cup_telephone/src/rust/api/get_ipv6.dart';

const int defaultP2PPort = 1145;

/// 把用户输入的地址补全为 libp2p multiaddr。
/// 已含协议前缀（以 '/' 开头）时原样返回，否则拼成 `/ip6/<addr>/tcp/<port>`。
String buildMultiaddr(String input) {
  final addr = input.trim();
  if (addr.isEmpty || addr.startsWith('/')) return addr;
  return '/ip6/$addr/tcp/$defaultP2PPort';
}

/// 需要监听的多地址列表。
/// OHOS 不允许绑定通配地址 `::`，改为依次绑定所有本机 IPv6 地址；
/// 其他平台用 `::` 监听所有接口。
List<String> listenMultiaddrs() {
  if (Platform.operatingSystem == 'ohos') {
    final addrs = getLocalIpv6Addresses();
    if (addrs.isNotEmpty) return addrs.map(buildMultiaddr).toList();
    return [buildMultiaddr('::1')];
  }
  return [buildMultiaddr('::')];
}
