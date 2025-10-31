# Deploy with docker on Linux:
docker run --rm --gpus all \
	-v /C/Git/NIE/DMR_Test/.cache/huggingface:/root/.cache/huggingface \
 	-e HF_TOKEN="$HUGGING_FACE_HUB_TOKEN" \
	-p 8000:80 \
	ghcr.io/huggingface/text-generation-inference:latest \
	--model-id Qwen/Qwen3-4B-Thinking-2507