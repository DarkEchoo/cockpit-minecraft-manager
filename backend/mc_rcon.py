#!/usr/bin/env python3
"""Small local-only Minecraft RCON client (stdlib; no secrets in process arguments).

Protocol: https://wiki.vg/RCON (little-endian length, id, type, body).
Only trusted root-owned per-server config files are accepted by the caller.
"""
import configparser
import pathlib
import socket
import struct


def _read_exact(sock, n):
    out = bytearray()
    while len(out) < n:
        part = sock.recv(n-len(out))
        if not part:
            raise ConnectionError('RCON socket disconnected')
        out.extend(part)
    return bytes(out)


def _packet(sock):
    (size,) = struct.unpack('<i', _read_exact(sock, 4))
    if not 10 <= size <= 1048576:
        raise ValueError('Invalid RCON response length')
    payload = _read_exact(sock, size)
    request_id, kind = struct.unpack('<ii', payload[:8])
    if not payload.endswith(b'\x00\x00'):
        raise ValueError('Malformed RCON response')
    return request_id, kind, payload[8:-2]


def _send(sock, request_id, kind, text):
    body = text.encode('utf-8')
    if len(body) > 4096:
        raise ValueError('RCON packet too large')
    data = struct.pack('<ii', request_id, kind) + body + b'\x00\x00'
    sock.sendall(struct.pack('<i', len(data)) + data)


def command(config_path, server_id, command_text, timeout=5):
    """Run a Minecraft command against loopback RCON, never a remote host."""
    conf = pathlib.Path(config_path)
    if conf.is_symlink() or not conf.is_file():
        raise ValueError('RCON configuration file missing or unsafe')
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read(str(conf), encoding='utf-8')
    if not cfg.has_section(server_id):
        raise ValueError('Server RCON profile missing')
    host = cfg.get(server_id, 'host')
    if host not in ('127.0.0.1', '::1'):
        raise ValueError('Only localhost RCON connections are allowed')
    port = cfg.getint(server_id, 'port')
    if not 1024 <= port <= 65535:
        raise ValueError('Invalid RCON port')
    password = cfg.get(server_id, 'passwd')
    if not password:
        raise ValueError('Empty RCON secret')
    with socket.create_connection((host, port), timeout=timeout) as sock:
        sock.settimeout(timeout)
        _send(sock, 101, 3, password)
        for _ in range(5):
            request_id, kind, _ = _packet(sock)
            if request_id == -1:
                raise PermissionError('Minecraft RCON authentication failed')
            if kind == 2 and request_id == 101:
                break
        else:
            raise RuntimeError('Minecraft RCON authentication not acknowledged')
        _send(sock, 102, 2, command_text)
        parts = []
        for i in range(16):
            try:
                request_id, kind, data = _packet(sock)
            except (socket.timeout, ConnectionError):
                # Some RCON servers close immediately after the last response.
                if parts:
                    break
                raise
            if request_id == -1:
                raise PermissionError('RCON request rejected')
            if request_id != 102:
                continue
            if kind != 0:
                raise ValueError('Unexpected RCON command reply type')
            parts.append(data)
            if sum(map(len, parts)) > 262144:
                raise ValueError('RCON response exceeded safe limit')
            sock.settimeout(0.15)
        return b''.join(parts).decode('utf-8', errors='replace').strip()
