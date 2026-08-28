use if_addrs::{get_if_addrs, IfAddr};

/// 获取本机所有非回环的 IPv6 地址。
#[flutter_rust_bridge::frb(sync)]
pub fn get_local_ipv6_addresses() -> Vec<String> {
    let mut addrs = Vec::new();

    if let Ok(ifaces) = get_if_addrs() {
        for iface in ifaces {
            if let IfAddr::V6(addr) = iface.addr {
                if !addr.ip.is_loopback() {
                    addrs.push(addr.ip.to_string());
                }
            }
        }
    }

    addrs
}
