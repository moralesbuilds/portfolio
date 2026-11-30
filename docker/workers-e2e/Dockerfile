# Self-contained e2e image: builds the OpenNext (Cloudflare) bundle of every
# worker in the monorepo, seeds the local D1/R2 state using the workers' own
# wrangler configs, and runs them compiled in a single `wrangler dev` process.
# Build context: repository root.

FROM ghcr.io/pnpm/pnpm:12.0.0 AS base
RUN pnpm runtime set node 26.8.1 -g
WORKDIR /app

# ---- Workspace dependencies (cached on manifests only) ----
FROM base AS dependencies
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY apps/ ./apps/
COPY packages/ ./packages/
RUN find apps packages -type f ! -name 'package.json' -delete
RUN --mount=type=cache,id=pnpm,target=/pnpm/store pnpm install --frozen-lockfile

# ---- e2e image ----
FROM base AS e2e

ARG USER_ID=1000
ARG GROUP_ID=1000

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates \
  && rm -rf /var/lib/apt/lists/*
COPY --from=ghcr.io/astral-sh/uv:0.13.9 /uv /uvx /bin/

RUN groupadd -g ${GROUP_ID} appuser && \
  useradd -u ${USER_ID} -g appuser -m appuser && \
  chown appuser:appuser /app

USER appuser

# Python used by the seeding scripts
COPY --chown=appuser:appuser .python-version ./
RUN uv python install

COPY --from=dependencies --chown=appuser:appuser /app/ ./
COPY --chown=appuser:appuser . .

# 1. Seed the local state
RUN pnpm --filter web exec wrangler d1 migrations apply contents-db --local \
  && pnpm --filter web exec wrangler d1 migrations apply metrics-db --local \
  && uv run ./scripts/upload_project.py ./examples/project_example.md --local \
  && uv run ./scripts/upload_blog_post.py ./examples/blog_post_example.md --local

# 2. Build the workers
ARG NEXT_PUBLIC_TURNSTILE_SITEKEY=1x00000000000000000000AA
ENV NEXT_PUBLIC_TURNSTILE_SITEKEY=${NEXT_PUBLIC_TURNSTILE_SITEKEY}
RUN pnpm -r --if-present run build:cf

ENV PORT=3000 \
  BASE_URL=http://localhost:3000 \
  TURNSTILE_SECRET=1x0000000000000000000000000000000AA \
  CONTACT_FORM_SALT=e2e-contact-form-salt \
  RESEND_API_KEY=re_e2e_dummy

COPY --chown=appuser:appuser --chmod=755 docker/workers-e2e/entrypoint.sh /usr/local/bin/e2e-entrypoint

EXPOSE 3000
CMD ["e2e-entrypoint"]
