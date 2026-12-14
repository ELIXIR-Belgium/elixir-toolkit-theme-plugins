require "jekyll"
require "set"

module Jekyll
    class Ett
        # Indexes built once per build from the pages Jekyll has already read,
        # instead of globbing and re-reading every Markdown file on disk each
        # time a tool tag or the resource table is rendered.
        # Rebuilt on every (re)build, so `jekyll serve` never shows stale data.
        module SiteIndex
            TOOL_TAG_REGEX = /\{%\s*tool\s*"([^"]+)"\s*%}/
            TOOLS_DATA_KEY = "tool_and_resource_list"

            class << self
                # tool id => [page_id, ...] of the pages that use {% tool "id" %}
                attr_reader :related_pages
                # tool id => [instance hash, ...]
                attr_reader :instances
                # contents of _data/tool_and_resource_list.yml
                attr_reader :tools

                def build(site)
                    docs = markdown_documents(site)
                    @tools = site.data[TOOLS_DATA_KEY] || []
                    @related_pages = build_related_pages(docs)
                    @instances = build_instances(site, docs, @tools)
                end

                def reset
                    @related_pages = nil
                    @instances = nil
                    @tools = nil
                end

                private

                # Markdown pages and collection documents (posts included),
                # sorted by path like the former Dir.glob
                def markdown_documents(site)
                    exts = site.config.fetch("markdown_ext", "md").to_s.split(",").map { |e| ".#{e.strip.downcase}" }
                    (site.pages + site.collections.values.flat_map(&:docs))
                        .select { |doc| exts.include?(File.extname(doc.relative_path).downcase) }
                        .sort_by(&:relative_path)
                end

                def build_related_pages(docs)
                    related = {}
                    docs.each do |doc|
                        page_id = doc.data["page_id"]
                        next if page_id.nil? || page_id.to_s.empty?

                        doc.content.to_s.scan(TOOL_TAG_REGEX).flatten.each do |tool_id|
                            (related[tool_id] ||= Set.new).add(page_id.to_s)
                        end
                    end
                    related.transform_values(&:to_a)
                end

                def build_instances(site, docs, tools)
                    instances = Hash.new { |h, k| h[k] = [] }

                    # 1) instances from national_resources in page front matter
                    docs.each do |doc|
                        resources = doc.data["national_resources"]
                        next unless resources.is_a?(Array)

                        resources.each do |res|
                            next unless res.is_a?(Hash)
                            inst_of = res["instance_of"]
                            next if inst_of.nil? || inst_of == "NA"

                            instances[inst_of] << {
                                "name"         => (res["name"] || res["id"] || "Instance"),
                                "url"          => res["url"],
                                "id"           => res["id"],
                                "country_code" => (doc.data["country_code"] || "").to_s,
                                "country_name" => (doc.data["title"] || "").to_s,
                                "page_path"    => site.in_source_dir(doc.relative_path),
                                "page_url"     => doc.url
                            }
                        end
                    end

                    # 2) instances from tool_and_resource_list.yml itself
                    tools.each do |tool|
                        next unless tool.is_a?(Hash)
                        parent_id = tool["instance_of"]
                        next if parent_id.nil? || parent_id == "NA"

                        instances[parent_id] << {
                            "name"         => (tool["name"] || tool["id"] || "Instance"),
                            "url"          => tool["url"],
                            "id"           => tool["id"],
                            "country_code" => "",
                            "country_name" => "",
                            "page_path"    => nil
                        }
                    end

                    instances
                end
            end
        end
    end

    Hooks.register :site, :post_read do |site|
        Jekyll::Ett::SiteIndex.build(site)
    end
end
