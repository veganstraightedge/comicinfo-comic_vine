# Calls the real Comic Vine API, and is skipped when COMIC_VINE_API_KEY isn't set.
RSpec.describe ComicInfo::ComicVine do
  subject(:comic_vine) do
    described_class.new api_key:    ENV.fetch('COMIC_VINE_API_KEY', ''),
                        user_agent: 'comicinfo-comic_vine-specs/1.0'
  end

  before { skip 'COMIC_VINE_API_KEY is not set' if ENV.fetch('COMIC_VINE_API_KEY', '').strip.empty? }

  context 'with the live API' do
    it 'finds Saga #1 and fills it in' do
      issue = ComicInfo.load fixture_path('saga_1_2012.xml')

      match = comic_vine.matches(issue).first
      expect(match.series).to eq 'Saga'
      expect(match.number).to eq '1'

      found = comic_vine.issue match
      expect(found.series).to eq 'Saga'
      expect(found.number).to eq '1'
      expect(found.year).to eq 2012
      expect(found.publisher).to eq 'Image'
      expect(found.writer).to include 'Brian K. Vaughan'
    end

    it 'reads Saga #1 from its page' do
      issue = ComicInfo.load fixture_path('saga_1_2012.xml')
      page  = comic_vine.matches(issue).first.site_url

      found = comic_vine.issue_at page
      expect(found.series).to eq 'Saga'
      expect(found.number).to eq '1'
      expect(found.web_links).to eq [page]
    end
  end
end
