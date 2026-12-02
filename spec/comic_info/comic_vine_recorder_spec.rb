RSpec.describe ComicInfo::ComicVine do
  subject(:comic_vine) do
    described_class.new api_key:    ComicVineServer::API_KEY,
                        base_url:   base_url,
                        recorder:   recorded,
                        user_agent: ComicVineServer::USER_AGENT
  end

  let(:base_url) { RSpec.configuration.comic_vine_server.base_url }
  let(:issue)    { ComicInfo.load fixture_path('futuristic_tales_1.xml') }
  let(:recorded) { RecordedResponses.new }

  it 'hands the recorder each response, parsed, with its URL' do
    match = comic_vine.matches(issue).first
    comic_vine.issue match

    paths = recorded.urls.map { URI(it).path.delete_prefix URI(base_url).path }
    expect(paths).to eq %w[search/ volumes/ issues/ issues/ issue/4000-140529/ volume/4050-23437/]
    expect(recorded.all[-2].body.dig(:results, :name)).to eq "Anda's Game"
  end

  it 'leaves the API key out of the URLs it hands over' do
    match = comic_vine.matches(issue).first
    comic_vine.issue match

    expect(recorded.urls.join(' ')).not_to include 'api_key'
    expect(recorded.urls.join(' ')).not_to include ComicVineServer::API_KEY
  end

  it 'hands it nothing when Comic Vine refuses' do
    wrong_key = described_class.new api_key: 'wrong', base_url:, recorder: recorded, user_agent: ComicVineServer::USER_AGENT

    expect { wrong_key.matches issue }.to raise_error ComicInfo::ComicVine::APIError
    expect(recorded.all).to be_empty
  end
end
