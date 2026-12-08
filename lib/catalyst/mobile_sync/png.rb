# frozen_string_literal: true

require "zlib"

module Catalyst
  module MobileSync
    # Reads the app logo and flattens it onto the background colour, in plain Ruby (Zlib only), so
    # the generator needs neither an image gem nor a command-line tool, and writes the same bytes
    # on every machine. It only understands what a logo export needs: 8-bit RGB or RGBA, not interlaced.
    class Png
      SIGNATURE = "\x89PNG\r\n\x1A\n".b
      RGB = 2
      RGBA = 6

      attr_reader :width, :height, :color_type

      def initialize(data)
        @data = data.b
        raise LogoError, "is not a PNG file" unless @data.start_with?(SIGNATURE)

        read_chunks
      end

      def alpha?
        color_type == RGBA
      end

      # The image as an RGB PNG with no alpha channel, which is what Apple requires of an app icon.
      # `background` is an [r, g, b] array.
      def flatten(background)
        return @data unless alpha?

        rows = pixel_rows.map do |row|
          flat = String.new(capacity: width * 3, encoding: Encoding::BINARY)
          flat << 0 # filter type: none
          row.each_slice(4) do |r, g, b, a|
            flat << blend(r, background[0], a) << blend(g, background[1], a) << blend(b, background[2], a)
          end
          flat
        end
        encode_rgb(rows.join)
      end

      private

      def read_chunks
        @compressed = String.new(encoding: Encoding::BINARY)
        offset = SIGNATURE.bytesize
        while offset + 8 <= @data.bytesize
          length = @data.byteslice(offset, 4).unpack1("N")
          type = @data.byteslice(offset + 4, 4)
          body = @data.byteslice(offset + 8, length)
          read_header(body) if type == "IHDR"
          @compressed << body if type == "IDAT"
          offset += length + 12
        end
        raise LogoError, "is not a readable PNG file" unless @width
      end

      def read_header(body)
        @width, @height, depth, @color_type, _compression, _filter, interlace = body.unpack("NNC5")
        return if depth == 8 && [RGB, RGBA].include?(@color_type) && interlace.zero?

        raise LogoError, "must be an 8-bit RGB or RGBA PNG that is not interlaced " \
                         "(export it again as a standard 24- or 32-bit PNG)"
      end

      # Each row as an array of RGBA bytes, with PNG's per-row filters undone.
      def pixel_rows
        stride = width * 4
        raw = Zlib::Inflate.inflate(@compressed)
        previous = Array.new(stride, 0)
        Array.new(height) do |y|
          filter = raw.getbyte(y * (stride + 1))
          row = raw.byteslice(y * (stride + 1) + 1, stride).bytes
          previous = unfilter(filter, row, previous)
        end
      rescue Zlib::Error
        raise LogoError, "is not a readable PNG file"
      end

      def unfilter(filter, row, previous)
        return row if filter.zero?

        row.each_index do |i|
          left = (i >= 4) ? row[i - 4] : 0
          up = previous[i]
          predictor = case filter
          when 1 then left
          when 2 then up
          when 3 then (left + up) / 2
          else paeth(left, up, (i >= 4) ? previous[i - 4] : 0)
          end
          row[i] = (row[i] + predictor) & 0xFF
        end
        row
      end

      def paeth(left, up, up_left)
        estimate = left + up - up_left
        distance_left = (estimate - left).abs
        distance_up = (estimate - up).abs
        distance_up_left = (estimate - up_left).abs
        if distance_left <= distance_up && distance_left <= distance_up_left
          left
        elsif distance_up <= distance_up_left
          up
        else
          up_left
        end
      end

      def blend(channel, background, alpha)
        (channel * alpha + background * (255 - alpha) + 127) / 255
      end

      def encode_rgb(raw)
        header = [width, height, 8, RGB, 0, 0, 0].pack("NNC5")
        SIGNATURE + chunk("IHDR", header) + chunk("IDAT", Zlib::Deflate.deflate(raw, Zlib::BEST_COMPRESSION)) + chunk("IEND", "")
      end

      def chunk(type, body)
        [body.bytesize].pack("N") + type + body + [Zlib.crc32(type + body)].pack("N")
      end
    end
  end
end
