import os, socket
from html import escape
from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse

app = FastAPI()

@app.get("/", response_class=HTMLResponse)
def home(request: Request):
    host = escape(socket.gethostname())
    ip = request.scope["server"][0]
    author = escape(os.getenv("AUTHOR", "unknown"))
    return f"<h1>Hostname: {host}</h1><p>IP: {ip}</p><p>Author: {author}</p>"

@app.get("/health")
def health():
    return {"status": "ok"}
