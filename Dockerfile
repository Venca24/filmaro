# --- Phase 1: Build (builder) ---
FROM docker.io/library/ruby:4.0.10-slim AS base

# Install system dependencies for building gems and running the app
# libcurl4-openssl-dev is required for the 'typhoeus' gem (via 'ethon')
RUN apt-get update -qq && apt-get install --no-install-recommends -y \
    build-essential \
    libcurl4-openssl-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY Gemfile Gemfile.lock ./

# Upgrade Bundler and install the Ruby dependencies
RUN gem update --system && gem install bundler -v 4.0.3 && bundle install

COPY . .


# --- Phase 2: Runtime ---
FROM docker.io/library/ruby:4.0.10-slim

LABEL org.opencontainers.image.title="Filmaro" \
      org.opencontainers.image.description="Free/libre film database presenting information from Wikidata" \
      org.opencontainers.image.authors="Václav Zouzalík <Vaclav.Zouzalik@seznam.cz>" \
      org.opencontainers.image.source="https://github.com/Venca24/filmaro" \
      org.opencontainers.image.licenses="GNU AGPL"

# Install runtime dependencies (libcurl4 is needed for typhoeus/ethon)
RUN apt-get update -qq && apt-get install --no-install-recommends -y \
    libcurl4 \
    libjemalloc2 \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s /usr/lib/*-linux-gnu/libjemalloc.so.2 /usr/lib/libjemalloc.so.2

# For security reasons run the app as user 'ruby' not 'root'
RUN useradd ruby --create-home --shell /bin/bash

WORKDIR /app

COPY --from=base /usr/local/bundle /usr/local/bundle

COPY --from=base --chown=ruby:ruby /app /app

USER ruby

ENV RACK_ENV="production"

# Tell the system to preload jemalloc before the standard glibc allocator
ENV LD_PRELOAD="/usr/lib/libjemalloc.so.2"

# Expose the port the app will be listening on (default in puma.rb is 3000)
EXPOSE 3000

CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
