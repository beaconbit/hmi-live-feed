#!/usr/bin/env python3
"""
Send hmi.jpg to Qwen-VL API and save response to response.json
"""

import os
import json
import base64
import requests
from pathlib import Path

def read_api_key():
    """Read QWEN_API_KEY from .env file"""
    env_path = Path(__file__).parent / '.env'
    if not env_path.exists():
        raise FileNotFoundError(f".env file not found at {env_path}")
    with open(env_path, 'r') as f:
        for line in f:
            line = line.strip()
            if line.startswith('QWEN_API_KEY='):
                return line.split('=', 1)[1]
    raise ValueError("QWEN_API_KEY not found in .env file")

def encode_image(image_path):
    """Read and base64 encode image file"""
    with open(image_path, 'rb') as f:
        image_data = f.read()
    return base64.b64encode(image_data).decode('utf-8')

def main():
    # Configuration
    api_key = read_api_key()
    image_path = Path(__file__).parent / 'hmi.jpg'
    output_path = Path(__file__).parent / 'response.json'
    api_url = "https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal/generation"
    model = "qwen-vl-plus"
    
    # Prompt from Go server
    prompt = """Analyze this screenshot of a computer screen. Classify the state as either 'error state', 'warning state', or 'normal state'. If there is error or warning text visible, extract it. Return JSON with fields 'state' and 'error_text'. Only output JSON, no other text."""
    
    # Check if image exists
    if not image_path.exists():
        print(f"Error: Image file not found at {image_path}")
        return 1
    
    # Encode image
    print(f"Encoding image {image_path}...")
    image_base64 = encode_image(image_path)
    
    # Construct payload
    payload = {
        "model": model,
        "input": {
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"text": prompt},
                        {"image": f"data:image/jpeg;base64,{image_base64}"}
                    ]
                }
            ]
        },
        "parameters": {}
    }
    
    # Send request
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json"
    }
    
    print(f"Sending request to {api_url}...")
    try:
        response = requests.post(api_url, json=payload, headers=headers, timeout=60)
        response.raise_for_status()
    except requests.exceptions.RequestException as e:
        print(f"Request failed: {e}")
        if hasattr(e, 'response') and e.response is not None:
            print(f"Response status: {e.response.status_code}")
            print(f"Response body: {e.response.text}")
        return 1
    
    # Parse response
    try:
        result = response.json()
    except json.JSONDecodeError as e:
        print(f"Failed to parse response as JSON: {e}")
        print(f"Raw response: {response.text}")
        return 1
    
    # Save response
    with open(output_path, 'w') as f:
        json.dump(result, f, indent=2)
    
    print(f"Response saved to {output_path}")
    
    # Print the text content if available
    try:
        choices = result.get('output', {}).get('choices', [])
        if choices:
            content = choices[0].get('message', {}).get('content', [])
            if content and len(content) > 0:
                text_content = content[0].get('text', 'No text content')
                print(f"\nModel response: {text_content}")
    except Exception as e:
        print(f"Could not extract text content: {e}")
    
    return 0

if __name__ == "__main__":
    exit(main())