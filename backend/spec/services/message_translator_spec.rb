require "rails_helper"

RSpec.describe MessageTranslator do
  describe ".translate" do
    it "sends the system prompt with the partner's display name and the original text, returning the AI response" do
      client = instance_double(OpenaiClient)
      allow(OpenaiClient).to receive(:new).and_return(client)
      allow(client).to receive(:chat).and_return("え、洗い物まだなの？")

      result = described_class.translate("洗い物しておいて", partner_display_name: "妻")

      expect(result).to eq("え、洗い物まだなの？")
      expect(client).to have_received(:chat).with(
        messages: [
          { role: "system", content: MessageTranslator.system_prompt("妻") },
          { role: "user", content: "洗い物しておいて" }
        ]
      )
    end
  end

  describe ".system_prompt" do
    it "embeds the given partner display name" do
      expect(described_class.system_prompt("妻")).to include("「妻」に置き換えます")
    end

    it "instructs not to add the display name when the original has no word for the partner" do
      expect(described_class.system_prompt("妻")).to include("「妻」を出力に含めません")
    end

    it "forbids attacks on personal attributes and threats so the teasing stays a joke" do
      prompt = described_class.system_prompt("妻")

      expect(prompt).to include("容姿・体型・性別・年齢・国籍・障害・職業・家族などの属性をからかわない")
      expect(prompt).to include("脅し・暴力・死・性的な表現・差別語・本気の罵倒は使わない")
    end
  end
end
