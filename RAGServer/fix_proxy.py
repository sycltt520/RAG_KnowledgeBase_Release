"""Fix Proxy v6 - Inline injection in proxy response"""

from http.server import HTTPServer, BaseHTTPRequestHandler
import urllib.request, urllib.error, json, sqlite3, sys, os, datetime

BACKEND_PORT = 8000; PROXY_PORT = 8080
if getattr(sys, 'frozen', False):
    _basedir = os.path.dirname(sys.executable)
else:
    _basedir = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(_basedir, "rag_kb.db")

def _query(sql, params=()):
    conn = sqlite3.connect(DB_PATH); conn.row_factory = sqlite3.Row
    c = conn.cursor(); c.execute(sql, params)
    rows = [dict(r) for r in c.fetchall()]; conn.close(); return rows

def _fix_ts(s):
    if not s: return ''
    s = str(s).strip().replace('T',' ').replace('Z','').split('.')[0]
    try:
        dt = datetime.datetime.strptime(s, '%Y-%m-%d %H:%M:%S')
        return (dt + datetime.timedelta(hours=8)).strftime('%Y-%m-%d %H:%M:%S')
    except: return s

def _fix_resp(body):
    try:
        d = json.loads(body); _fix_rec(d); return json.dumps(d, ensure_ascii=False).encode('utf-8')
    except: return body if isinstance(body, bytes) else body.encode('utf-8')

def _fix_rec(o):
    if isinstance(o, dict):
        for k in list(o.keys()):
            lk = k.lower()
            if lk in ('created_at','updated_at','upload_time','audit_time','audited_at'):
                if o.get(k): o[k] = _fix_ts(str(o[k]))
            elif isinstance(o[k], (dict,list)): _fix_rec(o[k])
    elif isinstance(o, list):
        for i in o: _fix_rec(i)

def _json(d, c=200):
    b = json.dumps(d, ensure_ascii=False).encode('utf-8')
    return c, [('Content-Type','application/json; charset=utf-8'),('Content-Length',str(len(b)))], b

def _should_fix_time(path):
    if '/upload' in path or '/ask-stream' in path or '/preview' in path: return False
    pl = path.lower()
    for p in ('/api/users','/api/logs','/api/documents?','/api/documents/all','/api/documents/public','/api/stats/admin','/api/stats/dashboard'):
        if p in pl: return True
    return False

UPLOAD_SCRIPT = '<script>(function(){var b=document.getElementById("uploadChooseBtn"),z=document.getElementById("uploadZone"),i=document.getElementById("fileInput");function o(e){if(e&&e.target&&("SELECT"===e.target.tagName||"INPUT"===e.target.tagName||"TEXTAREA"===e.target.tagName))return;i&&i.click()}if(b)b.onclick=o;if(z)z.onclick=o})();</script>'
EXPORT_SCRIPT = '<script>function exportQA(f){var m=$("#qaMessages .chat-message");if(!m.length){if(typeof showToast=="function")showToast("没有对话可以导出","warning");return;}var h="<html><head><meta charset=utf-8><title>对话记录</title><style>body{font-family:SimSun,serif;padding:20px;max-width:800px;margin:auto}h1{text-align:center;color:#333;border-bottom:2px solid #4f46e5;padding-bottom:10px}.msg{margin:15px 0;padding:12px;border-radius:8px}.user-msg{background:#e3f2fd}.bot-msg{background:#f3e5f5}.label{font-weight:bold;color:#555}.sources{font-size:13px;color:#666;margin-top:8px}</style></head><body>";h+="<h1>智能知识库 - 对话记录</h1><p style=text-align:center;color:#999;>导出时间: "+new Date().toLocaleString("zh-CN")+"</p><hr>";m.each(function(){var u=$(this).hasClass("user"),t=$(this).find(".chat-bubble").text().trim();h+="<div class=msg "+(u?"user-msg":"bot-msg")+"><div class=label>"+(u?"用户":"助手")+"</div><div>"+t.replace(/\n/g,"<br>")+"</div>";if(!u){var s=$(this).find(".chat-sources").text().trim();if(s)h+="<div class=sources>"+s+"</div>"}h+="</div>"});h+="<hr><p style=text-align:center;color:#999;font-size:12px;>智能知识库系统导出</p></body></html>";if(f=="docx"){var b=new Blob([h],{type:"application/msword"}),u=URL.createObjectURL(b),a=document.createElement("a");a.href=u;a.download="对话记录_"+new Date().toISOString().slice(0,10)+".doc";a.click();URL.revokeObjectURL(u);if(typeof showToast=="function")showToast("已导出Word","success")}else{var w=window.open("","_blank");w.document.write(h);w.document.close();w.focus();w.print();if(typeof showToast=="function")showToast("请选择另存为PDF","info")}}$(function(){if($("#qaForm").length&&!$(".export-qa-btn").length){var p=$("#qaForm").parent();$(\'<div class="d-flex justify-content-center gap-2 mt-2 flex-wrap"><button class="btn btn-sm btn-outline-success export-qa-btn" onclick="exportQA(\\\'pdf\\\')"><i class="bi bi-filetype-pdf"></i> 导出PDF</button><button class="btn btn-sm btn-outline-primary export-qa-btn" onclick="exportQA(\\\'docx\\\')"><i class="bi bi-filetype-docx"></i> 导出Word</button></div>\').appendTo(p)}});</script>'

class FixProxy(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def _proxy(self, m=None):
        u = f"http://127.0.0.1:{BACKEND_PORT}{self.path}"
        cl = int(self.headers.get('Content-Length', 0))
        d = self.rfile.read(cl) if cl > 0 else None
        r = urllib.request.Request(u, data=d, method=m or self.command)
        for k,v in self.headers.items():
            if k.lower() not in ('host',): r.add_header(k, v)
        is_s = '/api/qa/ask-stream' in self.path
        try:
            resp = urllib.request.urlopen(r, timeout=120 if is_s else 30)
            code = resp.status
            if is_s:
                self.send_response(code)
                for k,v in resp.headers.items():
                    if k.lower() not in ('transfer-encoding','connection','keep-alive','content-encoding','content-length'):
                        self.send_header(k, v)
                self.send_header('Cache-Control','no-cache'); self.send_header('X-Accel-Buffering','no')
                self.end_headers()
                while True:
                    c = resp.read(1024)
                    if not c: break
                    self.wfile.write(c); self.wfile.flush()
                return
            body = resp.read()
            if code == 200 and _should_fix_time(self.path):
                body = _fix_resp(body)
            if code == 200 and b'text/html' in resp.headers.get('content-type', '').encode():
                if 'documents' in self.path and b'</body>' in body:
                    body = body.replace(b'</body>', UPLOAD_SCRIPT.encode() + b'</body>')
                elif 'qa' in self.path and b'</body>' in body:
                    body = body.replace(b'</body>', EXPORT_SCRIPT.encode() + b'</body>')
            self.send_response(code)
            for k,v in resp.headers.items():
                lk = k.lower()
                if lk not in ('transfer-encoding','connection','keep-alive'):
                    if lk == 'content-length':
                        self.send_header(k, str(len(body)))
                    else:
                        self.send_header(k, v)
            self.end_headers()
            self.wfile.write(body)
        except urllib.error.HTTPError as e:
            b = e.read()
            self.send_response(e.code)
            for k,v in e.headers.items():
                if k.lower() not in ('transfer-encoding','connection','content-length'):
                    self.send_header(k, v)
            self.end_headers()
            self.wfile.write(b)
        except Exception as e:
            self.send_response(502)
            self.send_header('Content-Type','application/json; charset=utf-8')
            self.send_header('Cache-Control','no-cache')
            self.end_headers()
            self.wfile.write(json.dumps({"detail":f"Proxy error: {str(e)}"}).encode('utf-8'))

    def _fav(self):
        try:
            t = self.headers.get('Authorization','').replace('Bearer ','').strip()
            if not t: return self._serve(*_json({"items":[],"total":0,"page":1,"page_size":12}))
            uid = None
            try:
                import base64; ps = t.split('.')
                if len(ps)==3: pb=ps[1]; pad=4-len(pb)%4
                if pad!=4: pb+='='*pad; uid=json.loads(base64.b64decode(pb)).get('sub')
            except: pass
            if not uid: return self._serve(*_json({"items":[],"total":0,"page":1,"page_size":12}))
            pg=int(self._gp('page','1')); pgs=int(self._gp('page_size','12'))
            it=_query("SELECT d.id,d.user_id,d.filename,d.original_name,d.file_type,d.file_size,d.status,d.chunk_count,d.is_public,d.is_audited,d.upload_time,d.category_id,c.name as category_name FROM favorites f JOIN documents d ON d.id=f.document_id LEFT JOIN categories c ON c.id=d.category_id WHERE f.user_id=? ORDER BY f.created_at DESC LIMIT ? OFFSET ?", (uid, pgs, (pg-1)*pgs))
            tr=_query("SELECT COUNT(*) as c FROM favorites WHERE user_id=?", (uid,)); t=tr[0]['c'] if tr else 0
            for i in it:
                if i.get('upload_time'): i['upload_time']=_fix_ts(i['upload_time'])
            self._serve(*_json({"items":it,"total":t,"page":pg,"page_size":pgs}))
        except Exception as e: self._serve(*_json({"detail":str(e)},500))

    def _trends(self):
        try:
            conn=sqlite3.connect(DB_PATH); c=conn.cursor()
            c.execute("SELECT date(created_at) d,COUNT(*) cnt FROM conversations WHERE created_at>=date('now','-30 days') GROUP BY d ORDER BY d")
            rows=c.fetchall(); conn.close(); t=datetime.date.today(); al=[]
            for i in range(30):
                d=t-datetime.timedelta(days=29-i); ds=d.isoformat()
                ex=next(({"date":r[0],"count":r[1]} for r in rows if r[0]==ds),None)
                al.append(ex or {"date":ds,"count":0})
            self._serve(*_json({"trends":al}))
        except Exception as e: self._serve(*_json({"detail":f"Trends error: {str(e)}"},500))

    def _gp(self, n, d=''):
        from urllib.parse import urlparse, parse_qs
        return parse_qs(urlparse(self.path).query).get(n, [d])[0]

    def _serve(self, c, h, b):
        self.send_response(c)
        for k,v in h: self.send_header(k, v)
        self.end_headers(); self.wfile.write(b)

    def do_GET(self):
        p = self.path.split('?')[0]
        if p=='/api/stats/trends': self._trends()
        elif p in ('/api/favorites/','/api/favorites/mine','/api/favorites'): self._fav()
        else: self._proxy()

    def do_POST(self): self._trends() if '/api/stats/trends' in self.path else self._proxy()
    def do_PUT(self): self._proxy('PUT')
    def do_DELETE(self): self._proxy('DELETE')
    def do_OPTIONS(self):
        self.send_response(200)
        self.send_header('Access-Control-Allow-Origin','*')
        self.send_header('Access-Control-Allow-Methods','GET,POST,PUT,DELETE,OPTIONS')
        self.send_header('Access-Control-Allow-Headers','*')
        self.end_headers()

if __name__ == '__main__':
    print(f"Fix Proxy v6 on port {PROXY_PORT}, backend {BACKEND_PORT}")
    print(f"DB: {DB_PATH}")
    print("Fixes: QA stream, favorites API, timestamp UTC+8, upload click, export")
    httpd = HTTPServer(('127.0.0.1', PROXY_PORT), FixProxy)
    try: httpd.serve_forever()
    except KeyboardInterrupt: print("\nShutdown"); httpd.shutdown()
