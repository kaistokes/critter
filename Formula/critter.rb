class Critter < Formula
  desc "Critter that shows which Claude chats need you"
  homepage "https://github.com/kaistokes/critter"
  url "https://github.com/kaistokes/critter/releases/download/v1.0.0/Critter.zip"
  version "1.0.0"
  sha256 "02a217fb2db643a4c2f44f2d2da23b1bd7a95be09d7fb47464fd3467609b238a"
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
