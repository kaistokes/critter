#!/bin/bash
# Makes everything a release needs: dist/Critter.zip, its checksum, and Formula/critter.rb pointing at both.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(cat VERSION)
scripts/build-app.sh --universal
rm -rf dist
mkdir -p dist/zip
cp -R build/Critter.app LICENSE dist/zip/
(cd dist/zip && zip -qry -X ../Critter.zip Critter.app LICENSE)
rm -rf dist/zip
(cd dist && shasum -a 256 Critter.zip > Critter.zip.sha256)
SHA=$(cut -d' ' -f1 dist/Critter.zip.sha256)

cat > Formula/critter.rb <<RUBY
class Critter < Formula
  desc "Critter that shows which Claude chats need you"
  homepage "https://github.com/kaistokes/critter"
  url "https://github.com/kaistokes/critter/releases/download/v$VERSION/Critter.zip"
  version "$VERSION"
  sha256 "$SHA"
  license "MIT"

  depends_on macos: :sequoia

  def install
    prefix.install "Critter.app"
    (bin/"critter").write <<~SH
      #!/bin/bash
      exec open "#{opt_prefix}/Critter.app"
    SH
  end

  def caveats
    <<~TEXT
      Run critter to start it. To keep it running after a restart, choose
      Open at Login from the critter in the menu bar.
    TEXT
  end

  test do
    assert_predicate prefix/"Critter.app/Contents/MacOS/Critter", :executable?
  end
end
RUBY
echo "Packaged dist/Critter.zip $SHA"
