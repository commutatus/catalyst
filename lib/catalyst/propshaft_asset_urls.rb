require "propshaft/compiler"

module Catalyst
  # Catalyst's stylesheets write font and flag URLs from the asset root, as Sprockets expects. Propshaft
  # resolves them from the stylesheet's own folder, so this marks them as root paths before it does.
  class PropshaftAssetUrls < Propshaft::Compiler
    ROOT_URL = %r{url\((["']?)(?=(?:catalyst/webfonts|intl-tel-input)/)}

    def compile(asset, input)
      return input unless asset.logical_path.to_s.start_with?("catalyst/")

      input.gsub(ROOT_URL, 'url(\1/')
    end
  end
end
