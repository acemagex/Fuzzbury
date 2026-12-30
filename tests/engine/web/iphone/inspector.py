"""Listens to the console of a page in the simulator's Safari, and prints what it heard as JSON.

    python3 inspector.py http://localhost:8137/

It asks the way Safari's own Web Inspector on a Mac does, so it also hears what the browser itself has
to say, which a script in the page can't. Safari only tells what comes after it was asked: it prints
"listening" once it has, and goes on through reloads until its input is closed. Each message on the
line is a binary property list with its length in front.
"""
import glob
import json
import plistlib
import socket
import struct
import sys
import threading
import time
import uuid


def console(line, address, enough, seconds=120):
    me, sender = str(uuid.uuid4()), str(uuid.uuid4())
    found, trace, page = [], [], {}
    line.settimeout(0.5)

    def send(selector, **more):
        words = plistlib.dumps({'__selector': selector, '__argument': {'WIRConnectionIdentifierKey': me, **more}}, fmt=plistlib.FMT_BINARY)
        line.sendall(struct.pack('>I', len(words)) + words)

    def order(message):
        send('_rpc_forwardSocketData:', **page, WIRSenderKey=sender, WIRSocketDataKey=json.dumps(message).encode())

    def look(app, about):
        if about.get('WIRApplicationBundleIdentifierKey') == 'com.apple.mobilesafari':
            send('_rpc_forwardGetListing:', WIRApplicationIdentifierKey=app)

    def hear(selector, about):
        if selector == '_rpc_reportConnectedApplicationList:':
            for app, more in about['WIRApplicationDictionaryKey'].items():
                look(app, more)
        elif selector in ('_rpc_applicationConnected:', '_rpc_applicationUpdated:'):
            look(about.get('WIRApplicationIdentifierKey'), about)
        elif selector == '_rpc_applicationSentListing:' and not page:
            for one in about['WIRListingKey'].values():
                if str(one.get('WIRURLKey', '')).startswith(address):
                    page.update(WIRApplicationIdentifierKey=about['WIRApplicationIdentifierKey'], WIRPageIdentifierKey=one['WIRPageIdentifierKey'])
                    send('_rpc_forwardSocketSetup:', **page, WIRSenderKey=sender, WIRAutomaticallyPause=False, WIRMessageDataTypeChunkSupportedKey=0)
                    break
        elif selector == '_rpc_applicationSentData:':
            message = json.loads(about['WIRMessageDataKey'])
            trace.append(message.get('method', 'answer'))
            if message.get('method') == 'Target.targetCreated':
                target = message['params']['targetInfo']['targetId']
                trace.append(target)
                order({'id': 1, 'method': 'Target.sendMessageToTarget', 'params': {'targetId': target, 'message': json.dumps({'id': 2, 'method': 'Console.enable', 'params': {}})}})
            elif message.get('method') == 'Target.dispatchMessageFromTarget':
                inner = json.loads(message['params']['message'])
                if inner.get('method') == 'Console.messageAdded':
                    one = inner['params']['message']
                    found.append({k: one.get(k) for k in ('level', 'source', 'text', 'url', 'repeatCount')})
                elif 'error' in inner:
                    trace.append(inner['error'])
                elif inner.get('id') == 2:
                    print('listening', flush=True)

    send('_rpc_reportIdentifier:')
    start = time.time()
    waiting = b''
    while time.time() - start < seconds and not enough.is_set():
        try:
            more = line.recv(65536)
        except socket.timeout:
            continue
        if not more:
            trace.append('the line was closed')
            break
        waiting += more
        while len(waiting) >= 4 and len(waiting) >= 4 + struct.unpack('>I', waiting[:4])[0]:
            size = struct.unpack('>I', waiting[:4])[0]
            words, waiting = plistlib.loads(waiting[4:4 + size]), waiting[4 + size:]
            trace.append(words['__selector'])
            hear(words['__selector'], words.get('__argument', {}))
    return {'console': found, 'trace': trace[:300]}


if __name__ == '__main__':
    over = threading.Event()
    threading.Thread(target=lambda: (sys.stdin.read(), over.set()), daemon=True).start()
    places = glob.glob('/private/tmp/com.apple.launchd.*/com.apple.webinspectord_sim.socket')
    if len(places) != 1:
        sys.exit(f'{len(places)} lines to a simulator instead of one: {places}')
    unix = socket.socket(socket.AF_UNIX)
    unix.connect(places[0])
    print(json.dumps(console(unix, sys.argv[1], over)))
