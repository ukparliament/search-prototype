# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TermCombiner, type: :model do
  let(:term_combiner) { TermCombiner.new(terms) }

  context 'simple terms and user provided operators' do
    let(:terms) { ['fish', 'OR', 'chips'] }
    it 'combines into a query string' do
      expect(term_combiner.combine_terms).to eq("fish OR chips")
    end
  end
  context 'with multiple consecutive user provided operators' do
    let(:terms) { ['fish', 'AND', 'NOT', 'chips'] }
    it 'combines into a query string' do
      expect(term_combiner.combine_terms).to eq("fish AND NOT chips")
    end
  end
  context 'with modifier operators' do
    let(:terms) { ['fish', '-', 'chips'] }
    it 'combines into a query string without adding a space after the modifier symbol' do
      expect(term_combiner.combine_terms).to eq("fish -chips")
    end
  end

  context 'with multiple consecutive modifier operators' do
    let(:terms) { ['fish', '-', 'chips', '-', 'fingers'] }
    it 'combines into a query string without adding a space after the modifier symbol' do
      expect(term_combiner.combine_terms).to eq("fish -chips -fingers")
    end
  end

  context 'where no operators are provided by the user' do
    let(:terms) { ['fish', 'chips'] }
    it 'combines into a query string' do
      expect(term_combiner.combine_terms).to eq("fish AND chips")
    end
  end
  context 'where a term contains a space' do
    let(:terms) { ['fish OR chips', 'food'] }
    it 'wraps a query chunk in brackets before combining' do
      expect(term_combiner.combine_terms).to eq("(fish OR chips) AND food")
    end
  end
 end
