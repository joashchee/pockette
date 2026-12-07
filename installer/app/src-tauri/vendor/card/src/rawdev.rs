//! Opening a raw disk. `open_read` is read-only; `open_write` opens for reading and writing and is only ever called
//! after `card::recheck_for_write` passed on a fresh look at the disk.
//!
//! On macOS a raw device (`/dev/rdiskN`) is root-only. Two ways in: run as root, or `authopen`, which asks for the
//! password and hands back an open descriptor so the program itself never runs as root. Read-only, both ways ran on
//! the maintainer's Mac (2026-12-06). **`open_write` has never run on a real card**, directly or through authopen.

#![cfg(unix)]

use std::fs::{File, OpenOptions};
use std::io;
use std::mem::zeroed;
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::process::{Command, Stdio};

/// `/dev/diskN` or `diskN` -> `/dev/rdiskN` (raw, unbuffered, much faster than the block device).
pub fn raw_path(id: &str) -> String {
    let id = id.trim_start_matches("/dev/").trim_start_matches('r');
    format!("/dev/r{id}")
}

/// Open the raw device read-only; if the system says permission denied, ask through authopen.
pub fn open_read(id: &str) -> io::Result<File> {
    let path = raw_path(id);
    match OpenOptions::new().read(true).open(&path) {
        Ok(f) => Ok(f),
        Err(e) if e.kind() == io::ErrorKind::PermissionDenied => open_via_authopen(&path, libc::O_RDONLY),
        Err(e) => Err(e),
    }
}

/// Open the raw device for reading and writing (the write reads back what it wrote); if the system says permission
/// denied, ask through authopen. The caller has unmounted the disk and rechecked it just before.
pub fn open_write(id: &str) -> io::Result<File> {
    let path = raw_path(id);
    match OpenOptions::new().read(true).write(true).open(&path) {
        Ok(f) => Ok(f),
        Err(e) if e.kind() == io::ErrorKind::PermissionDenied => open_via_authopen(&path, libc::O_RDWR),
        Err(e) => Err(e),
    }
}

/// Ask `/usr/libexec/authopen` to open `path` with the `open(2)` `flags` (`-o`) and pass the descriptor back on a
/// socket (`-stdoutpipe`; with it, `-o O_RDWR` gives a descriptor for writing without authopen's `-w`, which copies
/// stdin instead).
pub fn open_via_authopen(path: &str, flags: libc::c_int) -> io::Result<File> {
    let mut fds = [0i32; 2];
    if unsafe { libc::socketpair(libc::AF_UNIX, libc::SOCK_STREAM, 0, fds.as_mut_ptr()) } != 0 {
        return Err(io::Error::last_os_error());
    }
    let (parent, child) = unsafe { (OwnedFd::from_raw_fd(fds[0]), OwnedFd::from_raw_fd(fds[1])) };
    let args = ["-stdoutpipe".to_owned(), "-o".into(), flags.to_string(), path.to_owned()];
    let mut proc = Command::new("/usr/libexec/authopen")
        .args(&args)
        .stdout(Stdio::from(child))
        .spawn()?;

    let mut byte = [0u8; 1];
    let mut iov = libc::iovec { iov_base: byte.as_mut_ptr().cast(), iov_len: 1 };
    let mut cbuf = [0u64; 16];
    let mut msg: libc::msghdr = unsafe { zeroed() };
    msg.msg_iov = &mut iov;
    msg.msg_iovlen = 1;
    msg.msg_control = cbuf.as_mut_ptr().cast();
    msg.msg_controllen = std::mem::size_of_val(&cbuf) as _;
    let n = unsafe { libc::recvmsg(parent.as_raw_fd(), &mut msg, 0) };
    let got = if n >= 0 {
        unsafe {
            let cm = libc::CMSG_FIRSTHDR(&msg);
            if !cm.is_null() && (*cm).cmsg_level == libc::SOL_SOCKET && (*cm).cmsg_type == libc::SCM_RIGHTS {
                Some(*(libc::CMSG_DATA(cm) as *const libc::c_int))
            } else {
                None
            }
        }
    } else {
        None
    };
    let status = proc.wait()?;
    match got {
        Some(fd) => Ok(unsafe { File::from_raw_fd(fd) }),
        None => Err(io::Error::new(
            io::ErrorKind::PermissionDenied,
            format!("authopen gave no descriptor (exit {status}); the password prompt was cancelled or refused"),
        )),
    }
}

/// Free bytes on the volume holding `path`.
pub fn free_bytes(path: &std::path::Path) -> io::Result<u64> {
    use std::os::unix::ffi::OsStrExt;
    let c = std::ffi::CString::new(path.as_os_str().as_bytes()).map_err(|e| io::Error::new(io::ErrorKind::InvalidInput, e))?;
    let mut s: libc::statvfs = unsafe { zeroed() };
    if unsafe { libc::statvfs(c.as_ptr(), &mut s) } != 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(s.f_bavail as u64 * s.f_frsize as u64)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn raw_path_forms() {
        assert_eq!(raw_path("disk4"), "/dev/rdisk4");
        assert_eq!(raw_path("/dev/disk4"), "/dev/rdisk4");
        assert_eq!(raw_path("rdisk4"), "/dev/rdisk4");
    }

    #[test]
    fn free_space_of_the_temp_dir_is_readable() {
        assert!(free_bytes(&std::env::temp_dir()).unwrap() > 0);
    }
}
