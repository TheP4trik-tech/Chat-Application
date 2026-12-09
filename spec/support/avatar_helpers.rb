module AvatarHelpers
  # A real 1x1 PNG (spec/fixtures/files/avatar.png)
  def avatar_upload
    Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/avatar.png"), "image/png")
  end

  # Text that only *claims* to be a PNG: the type must come from the bytes, not the name/header
  def fake_png_upload
    Rack::Test::UploadedFile.new(StringIO.new("<script>alert(1)</script>"), "image/png", original_filename: "evil.png")
  end

  # Valid PNG signature padded past the 2 MB limit
  def oversized_png_upload
    bytes = File.binread(Rails.root.join("spec/fixtures/files/avatar.png")) + ("\0" * (User::AVATAR_MAX_SIZE + 1))
    Rack::Test::UploadedFile.new(StringIO.new(bytes), "image/png", original_filename: "big.png")
  end
end

RSpec.configure { |config| config.include AvatarHelpers }
