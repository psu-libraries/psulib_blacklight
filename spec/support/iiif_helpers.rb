# frozen_string_literal: true

module IIIFHelpers
  # Stubs a single IIIF manifest URL with a fixture file for browser fetch requests
  #
  # @param manifest_fixture_path [String] path to fixture file relative to spec/fixtures/iiif/
  # @param manifest_url [String] the full URL to stub
  #
  # Example:
  #   stub_iiif_manifest('1267921_manifest.json', 'digital.libraries.psu.edu/iiif/info/Comparatist/manifest.json')
  def stub_iiif_manifest(manifest_fixture_path, manifest_url)
    manifest = File.read(
      Rails.root.join("spec/fixtures/iiif/#{manifest_fixture_path}")
    )

    script = <<~JS
      const originalFetch = window.fetch;

      window.fetch = (input, options) => {
        const url = typeof input === 'string' ? input : input.url;

        if (url.includes('#{manifest_url}')) {
          return Promise.resolve(
            new Response(#{manifest.to_json}, {
              status: 200,
              headers: {
                'Content-Type': 'application/json'
              }
            })
          );
        }

        return originalFetch(input, options);
      };
    JS

    @fetch_script_id = page.driver.browser.execute_cdp(
      'Page.addScriptToEvaluateOnNewDocument',
      source: script
    ).fetch('identifier')
  end

  # Stubs multiple IIIF manifest URLs with fixture files for browser fetch requests
  #
  # @param manifests [Hash] mapping of manifest URLs to fixture file paths
  #   Keys are full URLs to stub, values are fixture paths relative to spec/fixtures/iiif/
  #
  # Example:
  #   stub_multiple_iiif_manifests({
  #     'https://cdm17287.contentdm.oclc.org/iiif/info/maps1/9747/manifest.json' => '7280921_1_manifest.json',
  #     'https://cdm17287.contentdm.oclc.org/iiif/info/maps1/14127/manifest.json' => '7280921_2_manifest.json'
  #   })
  def stub_multiple_iiif_manifests(manifests)
    manifest_responses = {}
    manifests.each do |url, fixture_path|
      manifest_responses[url] = File.read(
        Rails.root.join("spec/fixtures/iiif/#{fixture_path}")
      )
    end

    script = <<~JS
      const originalFetch = window.fetch.bind(window);
      const manifestResponses = #{manifest_responses.to_json};

      window.fetch = (input, options) => {
        const url = input instanceof Request ? input.url : String(input);
        const manifestBody = manifestResponses[url];

        if (manifestBody) {
          return Promise.resolve(
            new Response(manifestBody, {
              status: 200,
              headers: {
                'Content-Type': 'application/json'
              }
            })
          );
        }

        return originalFetch(input, options);
      };
    JS

    @fetch_script_id = page.driver.browser.execute_cdp(
      'Page.addScriptToEvaluateOnNewDocument',
      source: script
    ).fetch('identifier')
  end

  # Cleans up IIIF manifest stubs added during test setup
  # Should be called in an after hook
  def cleanup_iiif_stubs
    if @fetch_script_id
      page.driver.browser.execute_cdp(
        'Page.removeScriptToEvaluateOnNewDocument',
        identifier: @fetch_script_id
      )
    end
  end
end

RSpec.configure do |config|
  config.include IIIFHelpers, type: :feature
end
