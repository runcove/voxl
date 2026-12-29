"""hello.py <port>: opens the viewer's WebSocket with VOXL_PASSWORD and prints its first message."""

import base64, os, socket, sys
s = socket.create_connection(("127.0.0.1", int(sys.argv[1])), timeout=10)
key = base64.b64encode(os.urandom(16)).decode()
s.sendall(("GET /ws HTTP/1.1\r\nHost: 127.0.0.1\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
           "Sec-WebSocket-Version: 13\r\nSec-WebSocket-Key: " + key + "\r\n"
           "Authorization: Bearer " + os.environ["VOXL_PASSWORD"] + "\r\n\r\n").encode())
buf = b""
def need(n):
    global buf
    while len(buf) < n:
        c = s.recv(65536)
        if not c:
            sys.exit("voxl closed the connection")
        buf += c
    out, buf = buf[:n], buf[n:]
    return out
while b"\r\n\r\n" not in buf:
    c = s.recv(65536)
    if not c:
        sys.exit("voxl closed the connection")
    buf += c
head, buf = buf.split(b"\r\n\r\n", 1)
status = head.split(b"\r\n")[0]
if status.split()[1:2] != [b"101"]:
    sys.exit("no WebSocket upgrade: " + status.decode())
while True:
    b0, b1 = need(2)
    n = b1 & 127
    n = int.from_bytes(need(2 if n == 126 else 8), "big") if n >= 126 else n
    data = need(n)
    if b0 & 15 == 1:
        print(data.decode())
        break
