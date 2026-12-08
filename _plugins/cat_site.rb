# frozen_string_literal: true
# 우아휴양림: 휴양림·수목원·치유의 숲·유아숲 × 지역 목록 페이지
require_relative 'cat_pages'

module WooaCatSite
  KINDS = {
    '전체' => ['all', '숲 여행지'],
    '휴양림' => ['forest', '자연휴양림'],
    '숙박' => ['stay', '숙박 가능한 자연휴양림'],
    '수목원' => ['arboretum', '수목원'],
    '치유' => ['healing', '치유의 숲'],
    '유아숲' => ['kidforest', '유아숲체험원']
  }.freeze

  SIDO = {
    '서울특별시' => '서울', '부산광역시' => '부산', '대구광역시' => '대구', '인천광역시' => '인천', '광주광역시' => '광주',
    '대전광역시' => '대전', '울산광역시' => '울산', '세종특별자치시' => '세종', '경기도' => '경기', '강원특별자치도' => '강원',
    '강원도' => '강원', '충청북도' => '충북', '충청남도' => '충남', '전북특별자치도' => '전북', '전라북도' => '전북',
    '전라남도' => '전남', '경상북도' => '경북', '경상남도' => '경남', '제주특별자치도' => '제주'
  }.freeze

  def self.rows(site, file)
    path = File.join(site.source, file)
    File.exist?(path) ? JSON.parse(File.read(path, encoding: 'utf-8')).reject { |r| r['slug'].to_s.empty? } : []
  end

  def self.facts(lines)
    lines.empty? ? '' : %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
  end

  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      pages = site.pages.select { |p| %w[forest arboretum healing kidforest].include?(p.data['layout']) }.map(&:url)
      link = ->(kind, slug) { pages.include?("/#{kind}/#{slug}/") ? "/#{kind}/#{slug}/" : nil }
      build = lambda do |kind, cats, name, addr, phone, extra, slug|
        parts = addr.to_s.split
        city = parts[1].to_s =~ /(시|군|구)\z/ ? parts[1] : ''
        { name: name, url: link.call(kind, slug), cats: ['전체'] + cats, sido: SIDO[parts[0]] || parts[0].to_s, city: city,
          dong: '', addr: addr, phone: phone.to_s.split("\n").first.to_s, sub: KINDS[cats.first][1], extra: extra.to_s }
      end
      items = WooaCatSite.rows(site, '_rawdata/forests.json').map do |r|
        cats = r['stayngPosblYn'] == 'Y' ? %w[휴양림 숙박] : %w[휴양림]
        build.call('forest', cats, r['rcrfrstNm'], r['rdnmadr'], r['telephoneNumber'], r['mainFcltyNm'].to_s.split('+').first(5).join(', '), r['slug'])
      end
      items += WooaCatSite.rows(site, '_rawdata/arboretum.json').map do |r|
        build.call('arboretum', %w[수목원], r['arbName'], r['address'], r['phone'], "#{r['overview'].to_s[0, 100]}…", r['slug'])
      end
      items += WooaCatSite.rows(site, '_rawdata/healing.json').map do |r|
        build.call('healing', %w[치유], r['healingNm'], r['address'], r['phone'], r['method'] && "신청 #{r['method']}", r['slug'])
      end
      items += WooaCatSite.rows(site, '_rawdata/kidforest.json').map do |r|
        extra = [r['operPeriod'] && "운영 #{r['operPeriod']}", r['participWay'] && "신청 #{r['participWay']}"].compact.join(' · ')
        build.call('kidforest', %w[유아숲], r['kfName'], r['address'], r['phone'], extra, r['slug'])
      end
      return if items.empty?

      builder = WooaCat::Builder.new(site, items, conf)
      n = builder.build
      site.pages.each do |page|
        next unless page.data['layout'].to_s.end_with?('region')

        sido = page.data['do_name'] || page.data['region'] || page.data['doShort']
        page.data['catLinks'] = builder.links_for(sido) if sido
      end
      Jekyll.logger.info 'CatGenerator:', "분류×지역 페이지 #{n}개"
    end

    private

    def conf
      {
        slugs: KINDS.to_h { |c, v| [c, v[0]] },
        labels: KINDS.to_h { |c, v| [c, v[1]] },
        title_tail: '위치·예약·안내',
        index_title: '지역별 휴양림·수목원·유아숲 찾기',
        index_lead: '자연휴양림, 수목원, 치유의 숲, 유아숲체험원을 시도와 시군구별로 볼 수 있습니다.',
        source: '산림청·지방자치단체 공공데이터 기준입니다. 예약 방법, 요금, 휴무일은 운영 기관에 확인하세요.',
        stats: method(:stats),
        faq: [
          ['예약이 필요한가요?', '휴양림 숙박과 유아숲 프로그램은 대부분 예약이 필요합니다. 운영 기관의 안내를 확인하세요.']
        ]
      }
    end

    def stats(list, _kind)
      kinds = WooaHub.tally(list.map { |i| i[:sub] })
      WooaCatSite.facts(kinds.size > 1 ? ["구성: #{kinds.map { |k, n| "#{k} #{WooaHub.comma(n)}곳" }.join(', ')}"] : [])
    end
  end
end
