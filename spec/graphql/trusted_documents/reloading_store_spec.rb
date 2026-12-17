# frozen_string_literal: true

RSpec.describe GraphQL::TrustedDocuments::ReloadingStore do
  let(:now) { [0.0] }
  let(:clock) { -> { now.first } }
  let(:digests) { ["first"] }
  let(:loads) { [] }
  let(:store) do
    described_class.new(min_interval: 10, clock:) do
      loads << now.first
      Set.new(digests)
    end
  end

  def advance(seconds)
    now[0] += seconds
  end

  it "does not load until the first lookup" do
    store

    expect(loads).to be_empty
  end

  it "is true for a digest in the loaded store" do
    expect(store.include?("first")).to be true
  end

  it "does not reload for a digest it already knows" do
    store.include?("first")
    advance(60)
    store.include?("first")

    expect(loads).to eq [0.0]
  end

  it "reloads for an unknown digest once min_interval has passed" do
    store.include?("first")
    digests << "second"
    advance(10)

    expect(store.include?("second")).to be true
    expect(loads).to eq [0.0, 10.0]
  end

  it "does not reload for an unknown digest within min_interval" do
    store.include?("first")
    digests << "second"
    advance(9)

    expect(store.include?("second")).to be false
    expect(loads).to eq [0.0]
  end

  context "when the loader raises" do
    let(:failing) { [false] }
    let(:store) do
      described_class.new(min_interval: 10, clock:) do
        loads << now.first
        raise IOError, "bucket is down" if failing.first

        Set.new(digests)
      end
    end

    before do
      store.include?("first")
      failing[0] = true
      advance(10)
    end

    it "raises the error" do
      expect { store.include?("second") }.to raise_error(IOError, "bucket is down")
    end

    it "keeps the documents it loaded before" do
      begin
        store.include?("second")
      rescue IOError
        nil
      end

      expect(store.include?("first")).to be true
    end

    it "waits min_interval before trying again" do
      begin
        store.include?("second")
      rescue IOError
        nil
      end
      advance(9)

      expect(store.include?("second")).to be false
      expect(loads).to eq [0.0, 10.0]
    end
  end

  context "when the loader raises and on_load_error is given" do
    let(:failing) { [false] }
    let(:load_errors) { [] }
    let(:store) do
      described_class.new(min_interval: 10, clock:, on_load_error: ->(error) { load_errors << error.message }) do
        loads << now.first
        raise IOError, "bucket is down" if failing.first

        Set.new(digests)
      end
    end

    it "passes the error to on_load_error instead of raising it" do
      failing[0] = true

      expect(store.include?("first")).to be false
      expect(load_errors).to eq ["bucket is down"]
    end

    it "keeps the documents it loaded before" do
      store.include?("first")
      failing[0] = true
      advance(10)

      expect(store.include?("second")).to be false
      expect(store.include?("first")).to be true
      expect(load_errors).to eq ["bucket is down"]
    end

    it "loads again once min_interval has passed" do
      failing[0] = true
      store.include?("first")
      failing[0] = false
      advance(10)

      expect(store.include?("first")).to be true
      expect(loads).to eq [0.0, 10.0]
    end
  end

  it "rejects on_load_error without call" do
    expect { described_class.new(min_interval: 10, on_load_error: "log it") { Set.new } }
      .to raise_error(ArgumentError, /on_load_error/)
  end

  it "reloads once when many threads look up unknown digests at the same time" do
    store.include?("first")
    advance(10)

    Array.new(5) { |index| Thread.new { store.include?("unknown-#{index}") } }.each(&:join)

    expect(loads).to eq [0.0, 10.0]
  end

  it "requires a loader block" do
    expect { described_class.new(min_interval: 10) }.to raise_error(ArgumentError, /block/)
  end
end
