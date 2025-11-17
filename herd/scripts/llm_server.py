# sheep_ai_server.py
from flask import Flask, request, jsonify
import requests
import threading

app = Flask(__name__)

OLLAMA_URL = "http://127.0.0.1:11434/api/chat"
MODEL = "mistral:7b" 


@app.route("/sheepquote", methods=["POST"])
def sheepquote():
    data = request.get_json()
    sheep_stats = data.get("sheep_stats", {})
    name = sheep_stats.get("name", "Sheep")

    fear = sheep_stats.get("fear", 0)
    if fear < 0.2:
        fear_desc = "not scared"
    elif fear < 0.4:
        fear_desc = "a little scared"   
    elif fear < 0.6:
        fear_desc = "scared"
    elif fear < 0.8:
        fear_desc = "very scared"
    else:
        fear_desc = "terrified"

    hunger = sheep_stats.get("hunger", 0)
    if hunger < 0.2:
        hunger_desc = "not hungry"
    elif hunger < 0.4:
        hunger_desc = "a little hungry"   
    elif hunger < 0.6:
        hunger_desc = "hungry"
    elif hunger < 0.8:
        hunger_desc = "very hungry"
    else:
        hunger_desc = "starving"
    
    grouping = sheep_stats.get("grouping", 0)
    if grouping < 0.2:
        grouping_desc = "not social"
    elif grouping < 0.4:
        grouping_desc = "a little social"   
    elif grouping < 0.6:
        grouping_desc = "social"
    elif grouping < 0.8:
        grouping_desc = "very social"
    else:
        grouping_desc = "clingy"

    prompt = (
        f"{name} is a sheep that has personality traits as follows: \n"
        f"Fear = {fear_desc}. \n"
        f"Hunger = {hunger_desc} \n"
        f"Social = {grouping_desc} \n"
        f"Write a VERY SHORT, funny one-liner in first person from the sheep's perspective based on these stats. Answer with the one-liner only!"
    )

    payload = {
        "model": MODEL,
        "messages": [
            {"role": "system", "content": "You are a funny sheep with personality, being herded by a dog named Tjalfred."},
            {"role": "user", "content": prompt},
        ],
        "stream": False
    }

    try:
        r = requests.post(OLLAMA_URL, json=payload, timeout=90)
        if r.status_code != 200:
            return jsonify({"quote": f"(HTTP {r.status_code})"})

        data = r.json()
        message = None

        # Handle different response structures
        if "choices" in data and len(data["choices"]) > 0:
            message = data["choices"][0].get("message", {}).get("content")
        elif "message" in data:
            message = data["message"].get("content")
        elif "response" in data:
            message = data["response"]

        if not message:
            message = "(no message content found)"

        return jsonify({"quote": message.strip()})

    except Exception as e:
        return jsonify({"quote": f"error: {str(e)}"})



# Pre-warm Ollama model in background
def warmup():
    try:
        print("Warming up Ollama model...")
        payload = {
            "model": MODEL,
            "messages": [
                {"role": "system", "content": "You are a sheep warming up."},
                {"role": "user", "content": "Say baa."}
            ],
            "stream": False
        }
        requests.post(OLLAMA_URL, json=payload, timeout=90)
        print("Ollama model warmed up and ready!")
    except Exception as e:
        print("Warmup failed:", e)


if __name__ == "__main__":
    threading.Thread(target=warmup, daemon=True).start()
    print("Sheep AI server running on http://127.0.0.1:5000")
    app.run(port=5000)
