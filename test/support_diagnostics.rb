# 診断のテストで外部に通信しないための代役
module DiagnosticsTestHelper
  FIXTURES = Rails.root.join('test/fixtures/files/diagnostics')

  class FakeHttp
    def initialize(html: nil, headers: {}, status: 200, elapsed_ms: 120, final_url: nil, review_error: nil)
      @html = html
      @headers = headers
      @status = status
      @elapsed_ms = elapsed_ms
      @final_url = final_url
      @review_error = review_error
    end

    def get_json(url)
      raise Diagnostics::Http::FetchError, @review_error if @review_error && url.include?('customerreviews')

      if url.include?('/lookup')
        JSON.parse(File.read(FIXTURES.join('ios_lookup.json')))
      elsif url.include?('page=1')
        JSON.parse(File.read(FIXTURES.join('ios_reviews.json')))
      else
        { 'feed' => {} }
      end
    end

    def get_web_page(url)
      Diagnostics::Http::Response.new(status: @status, headers: { 'content-type' => 'text/html; charset=utf-8' }.merge(@headers),
                                      body: @html || File.read(FIXTURES.join('web_page.html')),
                                      final_url: @final_url || url, elapsed_ms: @elapsed_ms)
    end
  end

  class FakeAdvisor
    attr_reader :calls

    def initialize(result = nil)
      @result = result
      @calls = 0
    end

    def advise(findings:, **)
      @calls += 1
      @result || {
        'summary' => 'AIの講評',
        'top_improvements' => [{ 'title' => 'AIの提案', 'reason' => '理由', 'how' => '手順',
                                 'category' => findings.first['category'], 'finding_ids' => [findings.first['id']] }],
        'category_comments' => {}
      }
    end
  end
end
