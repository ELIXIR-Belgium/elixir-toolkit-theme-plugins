require "jekyll"
require "set"

module Jekyll
    class Ett
        module ToolTableFilter
            def add_related_pages(data)
                return [] if data.nil?
                return data unless data.is_a?(Array)

                related_pages = Jekyll::Ett::SiteIndex.related_pages || load_page_data
                instances_index = Jekyll::Ett::ToolTag.instances_index

                data.each do |tool|
                    next unless tool.is_a?(Hash)

                    if tool["id"] && related_pages[tool["id"]]
                        tool["related_pages"] = related_pages[tool["id"]].to_a
                    end

                    if tool["id"] && instances_index[tool["id"]]
                        tool["instances"] = instances_index[tool["id"]]
                    end
                end

                data
            end

            private

            # Fallback when no site index was built (filter used outside a Jekyll build)
            def load_page_data
                @related_pages = {}
                pages_path = File.join(Dir.pwd, "**", "*.md")

                Dir.glob(pages_path).each do |f|
                    file = File.read(f)
                    page_id_matches = file.match(/page_id:\s*(\w+)/)
                    next unless page_id_matches

                    page_id = page_id_matches[1]

                    file.scan(/\{%\s*tool\s*"([^"]+)"\s*%}/).flatten.each do |m|
                        @related_pages[m] ||= Set.new
                        @related_pages[m].add(page_id)
                    end
                end
                @related_pages
            end
        end
    end

    Liquid::Template.register_filter(Jekyll::Ett::ToolTableFilter)
end
