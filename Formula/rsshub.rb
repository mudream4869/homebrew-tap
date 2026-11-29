class Rsshub < Formula
  desc "Extensible RSS feed generator"
  homepage "https://docs.rsshub.app"
  url "https://github.com/DIYgod/RSSHub.git",
      tag:      "v2026.11.26-8765.g256d4ff",
      revision: "256d4ff365ae2f2fae208d9fee0501e4d256777e"
  license "AGPL-3.0-only"
  head "https://github.com/DIYgod/RSSHub.git", branch: "master"

  depends_on "pnpm" => :build
  depends_on "node"

  def install
    # 不下載 Chromium
    ENV["PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD"] = "1"
    system "pnpm", "install", "--frozen-lockfile"
    system "pnpm", "run", "build"
    system "pnpm", "prune", "--prod"
    # header 太小，brew 改不了 dylib ID；刪掉後 oxc-parser 會退回 wasm binding
    rm Dir["node_modules/.pnpm/@oxc-parser+binding-*/node_modules/@oxc-parser/*/*.node"]
    libexec.install "dist", "node_modules", "package.json"

    (bin/"rsshub").write <<~SH
      #!/bin/bash
      export NODE_ENV=production
      exec "#{formula_opt_bin("node")}/node" --max-http-header-size=32768 "#{libexec}/dist/index.mjs" "$@"
    SH
  end

  def caveats
    <<~EOS
      Listens on http://127.0.0.1:1200 (override with PORT).
      The service reads config from #{var}/rsshub/.env
      Puppeteer-based routes need CHROMIUM_EXECUTABLE_PATH set in .env.
    EOS
  end

  service do
    run opt_bin/"rsshub"
    working_dir var/"rsshub"
    keep_alive true
    log_path var/"log/rsshub.log"
    error_log_path var/"log/rsshub.log"
  end

  test do
    port = free_port
    pid = spawn({ "PORT" => port.to_s }, bin/"rsshub")
    begin
      output = shell_output("curl -s --retry 60 --retry-delay 1 --retry-connrefused http://127.0.0.1:#{port}/healthz")
      assert_equal "ok", output
    ensure
      Process.kill("TERM", pid)
      Process.wait(pid)
    end
  end
end
