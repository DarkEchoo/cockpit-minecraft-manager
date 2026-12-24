#!/usr/bin/env python3
"""Local mock RCON server protocol tests. No Minecraft process needed."""
import configparser
import pathlib
import socket
import struct
import sys
import tempfile
import threading
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / 'backend'))
from mc_rcon import command


def read_exact(conn, size):
    chunks=[]
    while size:
        part=conn.recv(size)
        if not part:raise RuntimeError('Client disconnected')
        chunks.append(part);size-=len(part)
    return b''.join(chunks)


def receive(conn):
    size=struct.unpack('<i', read_exact(conn,4))[0]
    buf=read_exact(conn,size)
    return (*struct.unpack('<ii',buf[:8]),buf[8:-2].decode())


def respond(conn,req,kind,data=''):
    raw=struct.pack('<ii',req,kind)+data.encode()+b'\x00\x00'
    conn.sendall(struct.pack('<i',len(raw))+raw)


def test_rcon():
    listener=socket.socket()
    listener.bind(('127.0.0.1',0))
    listener.listen(1)
    port=listener.getsockname()[1]
    errors=[]
    def server():
        try:
            conn,_=listener.accept()
            with conn:
                rid,kind,password=receive(conn)
                assert (rid,kind,password)==(101,3,'test-secret')
                respond(conn,101,0)
                respond(conn,101,2)
                rid,kind,cmd=receive(conn)
                assert (rid,kind,cmd)==(102,2,'list')
                respond(conn,102,0,'There are 0 players online.')
        except Exception as exc:
            errors.append(exc)
        finally:
            listener.close()
    worker=threading.Thread(target=server,daemon=True)
    worker.start()
    with tempfile.TemporaryDirectory() as dirname:
        config=pathlib.Path(dirname)/'rcon.conf'
        config.write_text(f'[test]\nhost = 127.0.0.1\nport = {port}\npasswd = test-secret\n')
        answer=command(config,'test','list',timeout=3)
    worker.join(timeout=3)
    assert not errors,errors
    assert answer=='There are 0 players online.',answer


if __name__=='__main__':
    test_rcon()
    print('PASS: local RCON authentication and command packet handling')
