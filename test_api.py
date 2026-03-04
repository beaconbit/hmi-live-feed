#!/usr/bin/env python3
import os
import base64
import json
import subprocess

# Read API key
with open('.env', 'r') as f:
    for line in f:
        if line.startswith('QWEN_API_KEY='):
            api_key = line.strip().split('=',1)[1]
            break

# Encode test.jpg
with open('test.jpg', 'rb') as f:
    image_b64 = base64.b64encode(f.read()).decode()

payload = {
    "model": "qwen-vl-plus",
    "input": {
        "messages": [
            {
                "role": "user",
                "content": [
                    {"text": "test"},
                    {"image": f"data:image/jpeg;base64,{image_b64}"}
                ]
            }
        ]
    },
    "parameters": {}
}

with open('/tmp/payload.json', 'w') as f:
    json.dump(payload, f)

cmd = [
    'curl', '-v',
    '-X', 'POST',
    'https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal/generation',
    '-H', f'Authorization: Bearer {api_key}',
    '-H', 'Content-Type: application/json',
    '-d', '@/tmp/payload.json',
    '--max-time', '30'
]

print('Running curl...')
result = subprocess.run(cmd, capture_output=True, text=True)
print('STDOUT:', result.stdout)
print('STDERR:', result.stderr)
print('Return code:', result.returncode)