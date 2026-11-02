from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from functools import partial

if __name__ == '__main__':
    folder = Path(__file__).resolve().parent
    handler = partial(SimpleHTTPRequestHandler, directory=str(folder))
    print('CycleCare redesign: http://127.0.0.1:4178/', flush=True)
    print('Press Ctrl+C to stop. This preview never opens app data.', flush=True)
    ThreadingHTTPServer(('127.0.0.1',4178),handler).serve_forever()
