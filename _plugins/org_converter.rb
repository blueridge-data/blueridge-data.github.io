# Renders .org pages with org-ruby, so a page can be written in Org or
# Markdown. (The jekyll-org gem is unmaintained and broken on Ruby 3+.)
#
# An .org page still needs YAML front matter (--- ... ---) at the top so
# Jekyll processes it; everything after that is plain Org.
require "org-ruby"
require "rouge"
require "cgi"

module Jekyll
  class OrgConverter < Converter
    safe true
    priority :low

    def matches(ext)
      ext =~ /^\.org$/i
    end

    def output_ext(_ext)
      ".html"
    end

    def convert(content)
      html = Orgmode::Parser.new(content).to_html

      # Org "* Heading" becomes <h1>; shift down one level because the
      # layout already renders the page title as <h1>.
      html = html.gsub(%r{<(/?)h([1-5])([ >])}) { "<#{$1}h#{$2.to_i + 1}#{$3}" }

      # Highlight #+begin_src blocks with Rouge, same as Markdown code blocks.
      html.gsub(%r{<pre class="src" lang="([^"]*)">\n?(.*?)</pre>}m) do
        lang = Regexp.last_match(1)
        code = CGI.unescapeHTML(Regexp.last_match(2))
        lexer = Rouge::Lexer.find_fancy(lang, code) || Rouge::Lexers::PlainText
        body = Rouge::Formatters::HTML.new.format(lexer.lex(code))
        %(<div class="language-#{lang} highlighter-rouge"><div class="highlight"><pre class="highlight"><code>#{body}</code></pre></div></div>)
      end
    end
  end
end
