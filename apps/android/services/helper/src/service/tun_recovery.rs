// sing-tun v0.4.29 derives the requested adapter GUID from MD5("wintun" +
// device name) in native byte order. The interface alias can be renamed by
// Windows, so an alias or a recycled interface index alone is never enough.
const FLUX6_GUID: u128 = 0xec22d679_44e9_f45a_27e7_c46ecbe6839a;

fn stale_adapter(guid: u128, alias: &str, down: bool, disconnected: bool) -> bool {
    guid == FLUX6_GUID
        && down
        && disconnected
        && (alias == "Flux6"
            || alias.strip_prefix("Flux6 ").is_some_and(|suffix| {
                !suffix.is_empty() && suffix.bytes().all(|c| c.is_ascii_digit())
            }))
}

fn auto_route(metric: u32, managed: bool, local: bool, published: bool) -> bool {
    // Private-network exclusions split the default route into many prefixes.
    metric == 0 && managed && !local && !published
}

#[cfg(all(windows, feature = "windows-service"))]
pub(super) fn cleanup() -> std::io::Result<()> {
    use std::{io, mem, ptr, slice};
    use windows_sys::core::GUID;
    use windows_sys::Win32::Foundation::{ERROR_NOT_FOUND, NO_ERROR};
    use windows_sys::Win32::NetworkManagement::IpHelper::{
        ConvertInterfaceGuidToLuid, DeleteIpForwardEntry2, FreeMibTable, GetIfEntry2,
        GetIpForwardTable2, MIB_IF_ROW2, MIB_IPFORWARD_ROW2, MIB_IPFORWARD_TABLE2,
    };
    use windows_sys::Win32::NetworkManagement::Ndis::{
        IfOperStatusDown, MediaConnectStateDisconnected, NET_LUID_LH,
    };
    use windows_sys::Win32::Networking::WinSock::{AF_UNSPEC, MIB_IPPROTO_NETMGMT};

    // Resolve the derived GUID to the current LUID and recheck the link
    // before deleting each exact row. An unconfirmed link is left alone.
    let mut luid: NET_LUID_LH = unsafe { mem::zeroed() };
    let guid = GUID::from_u128(FLUX6_GUID);
    if unsafe { ConvertInterfaceGuidToLuid(&guid, &mut luid) } != NO_ERROR {
        return Ok(());
    }
    let inactive = || {
        let mut row: MIB_IF_ROW2 = unsafe { mem::zeroed() };
        row.InterfaceLuid = luid;
        if unsafe { GetIfEntry2(&mut row) } != NO_ERROR {
            return false;
        }
        let id = row.InterfaceGuid;
        let value = (u128::from(id.data1) << 96)
            | (u128::from(id.data2) << 80)
            | (u128::from(id.data3) << 64)
            | u128::from(u64::from_be_bytes(id.data4));
        let end = row
            .Alias
            .iter()
            .position(|&c| c == 0)
            .unwrap_or(row.Alias.len());
        stale_adapter(
            value,
            &String::from_utf16_lossy(&row.Alias[..end]),
            row.OperStatus == IfOperStatusDown,
            row.MediaConnectState == MediaConnectStateDisconnected,
        )
    };
    if !inactive() {
        return Ok(());
    }
    let mut table: *mut MIB_IPFORWARD_TABLE2 = ptr::null_mut();
    let code = unsafe { GetIpForwardTable2(AF_UNSPEC, &mut table) };
    if code != NO_ERROR {
        return Err(io::Error::from_raw_os_error(code as i32));
    }
    // SAFETY: the successful call allocated NumEntries contiguous rows at
    // Table. Copy only matching rows before returning the buffer to IP Helper.
    let routes: Vec<_> = unsafe {
        let rows = slice::from_raw_parts(
            ptr::addr_of!((*table).Table).cast::<MIB_IPFORWARD_ROW2>(),
            (*table).NumEntries as usize,
        );
        let owned = rows
            .iter()
            .filter(|r| {
                r.InterfaceLuid.Value == luid.Value
                    && auto_route(
                        r.Metric,
                        r.Protocol == MIB_IPPROTO_NETMGMT,
                        r.Loopback != 0,
                        r.Publish != 0,
                    )
            })
            .copied()
            .collect();
        FreeMibTable(table.cast());
        owned
    };
    for row in routes {
        if !inactive() {
            break;
        }
        let code = unsafe { DeleteIpForwardEntry2(&row) };
        if code != NO_ERROR && code != ERROR_NOT_FOUND {
            return Err(io::Error::from_raw_os_error(code as i32));
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn recovery_requires_a_disconnected_flux6_adapter() {
        for name in ["Flux6", "Flux6 2"] {
            assert!(stale_adapter(FLUX6_GUID, name, true, true));
            assert!(!stale_adapter(0, name, true, true));
            assert!(!stale_adapter(FLUX6_GUID, name, false, true));
            assert!(!stale_adapter(FLUX6_GUID, name, true, false));
        }
        for name in ["Flux6 VPN", "Flux6 ", "Flux60", "FreeV6TUN", "Wi-Fi"] {
            assert!(!stale_adapter(FLUX6_GUID, name, true, true));
        }
    }

    #[test]
    fn leaves_non_tun_routes_alone() {
        assert!(auto_route(0, true, false, false));
        assert!(!auto_route(1, true, false, false));
        assert!(!auto_route(0, false, false, false));
        assert!(!auto_route(0, true, true, false));
        assert!(!auto_route(0, true, false, true));
    }
}
