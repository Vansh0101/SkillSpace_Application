# SkillSpace v1.0.0

SkillSpace is a static campus workshop reservation demo.

## Technologies

- HTML
- CSS
- JavaScript
- Node.js
- Python

## Requirements

- Python 3
- Node.js 20+

## Run locally

From the project root:

python3 -m http.server 8000 --bind 127.0.0.1 --directory site

Open:

http://localhost:8000/

## Run tests

node --test tests/workshops.test.js

## Health check

curl -f http://localhost:8000/health.json

## Version check

curl -f http://localhost:8000/version.json

## Expected baseline

- 6 workshops
- 40 seats
- 0 reservations
- Version 1.0.0
- 6 passing tests

## Notes

Reservations are stored in browser localStorage.

No backend or database is required.