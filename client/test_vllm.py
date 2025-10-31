import os
from openai import OpenAI

client = OpenAI(base_url="http://localhost:8000/v1", api_key=os.getenv("OPEN_AI_KEY","dummy"))

resp = client.chat.completions.create(
    model="local",
    messages=[
        {"role":"system","content":"Você é um assistente útil."},
        {"role":"user","content":"Diga olá em português e em inglês."}
    ],
    temperature=0.2,
    max_tokens=128,
)
print(resp.choices[0].message.content)