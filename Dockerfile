FROM python:3.12-slim

WORKDIR /app

COPY loja/ loja/
COPY dados/ dados/

CMD ["python", "-m", "loja"]
