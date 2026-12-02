require 'comicinfo'
require_relative 'comic_vine/client'
require_relative 'comic_vine/errors'
require_relative 'comic_vine/found_issue'
require_relative 'comic_vine/version'

module ComicInfo
  # Looks up comic details in Comic Vine, https://comicvine.gamespot.com
  #
  #   comic_vine = ComicInfo::ComicVine.new api_key: key, user_agent: 'MyApp/1.0'
  #   matches    = comic_vine.matches issue
  #   found      = comic_vine.issue matches.first
  #   updated    = issue.with_blanks_filled_from found
  #
  # Comic Vine's terms: non-commercial use only, and whatever shows its data links back to it.
  # An API key comes with a free account: https://comicvine.gamespot.com/api/
  class ComicVine
    BASE_URL = 'https://comicvine.gamespot.com/api/'.freeze

    # - api_key: the account's Comic Vine API key
    # - user_agent: names the app, such as "MyApp/1.0". Comic Vine refuses generic HTTP clients
    # - base_url: where the API is, for testing against a server of your own
    # - recorder: is handed each response Comic Vine answers with, such as comicinfo-local's, to keep
    def initialize api_key:, user_agent:, base_url: BASE_URL, recorder: nil
      @client = Client.new(api_key:, base_url:, recorder:, user_agent:)
    end

    def name     = 'Comic Vine'
    def home_url = 'https://comicvine.gamespot.com/'

    # What the issue still needs before it can be searched for, or nil
    def missing_details issue
      return if present(issue.series) && present(issue.number)

      'Comic Vine needs a Series and a Number to search for.'
    end

    # The issues with the issue's number in every series whose name matches its series, best first.
    #
    # Comic Vine's search finds the best few series, and its list finds up to 100 more, newest first,
    # so a recent series of a common name isn't missed.
    def matches issue
      searched = client.search_volumes issue.series
      listed   = client.list_volumes issue.series

      volumes_by_id = (searched + listed).uniq { it[:id] }.to_h { [it[:id], it] }
      searched_ids  = searched.map { it[:id] }.uniq
      listed_ids    = listed.map { it[:id] }.uniq - searched_ids

      # The issues list stops at 100 results, so the search's few, best series are asked about apart
      # from the list's many, and first.
      found = [searched_ids, listed_ids].reject(&:empty?).flat_map do |volume_ids|
        client.find_issues number: issue.number, volume_ids:
      end

      matches = found.uniq { it[:id] }.map do |found_issue|
        volume = volumes_by_id[found_issue.dig(:volume, :id)]

        match_for found_issue, volume:
      end

      issue.rank matches
    end

    # Everything Comic Vine knows about the match's issue and its series, as a ComicInfo::Issue
    def issue match
      id = Integer match.id, 10, exception: false
      raise APIError, "No issue with the ID #{match.id}" unless id

      issue_with_id id
    end

    # Everything Comic Vine knows about the issue whose page on its site is url, as a
    # ComicInfo::Issue, or nil when url isn't a Comic Vine issue page.
    #
    # The page's last path part, 4000- and the issue's ID, is what's read; the slug before it isn't.
    def issue_at url
      page = parsed url
      return unless page && page.host == URI.parse(home_url).host

      id = issue_id page.path.split('/').last.to_s
      issue_with_id id if id
    end

    private

    attr_reader :client

    # The issue with Comic Vine's id, and its series
    def issue_with_id id
      found  = client.issue id
      volume = client.volume found.dig(:volume, :id)

      FoundIssue.new(issue: found, volume:).to_issue
    end

    # The URL, parsed, or nil when it isn't one
    def parsed url
      URI.parse url.to_s
    rescue URI::InvalidURIError
      nil
    end

    # Comic Vine's issue ID, from a page's last path part, 4000- then the ID, or nil
    def issue_id path_part
      prefix = '4000-'
      return unless path_part.start_with? prefix

      Integer path_part.delete_prefix(prefix), 10, exception: false
    end

    # One issue from the issues list, in its volume, as a match
    def match_for found, volume:
      series      = found.dig(:volume, :name) || volume&.dig(:name) || ''
      start_year  = present volume&.dig(:start_year)
      year        = start_year ? " (#{start_year})" : ''
      cover_date  = "Cover date #{present(found[:cover_date]) || 'unknown'}"
      publisher   = present volume&.dig(:publisher, :name)
      details     = [publisher, cover_date].compact.join ' · '

      Match.new cover_date: found[:cover_date],
                details:,
                heading:    "#{series}#{year} ##{found[:issue_number]}",
                id:         found[:id].to_s,
                number:     found[:issue_number],
                series:,
                site_url:   found[:site_detail_url],
                title:      present(found[:name])
    end

    # The text, trimmed, or nil when it's blank
    def present text
      trimmed = text.to_s.strip

      trimmed unless trimmed.empty?
    end
  end
end
