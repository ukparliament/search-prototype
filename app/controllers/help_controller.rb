class HelpController < ApplicationController

  layout 'help'

  def index
    @page_title = 'Help'
    @description = 'Useful information for using Parliamentary Search.'
    @crumb << { label: @page_title, url: nil }
  end

  def query_syntax
    @page_title = 'Query syntax'
    @description = 'Help with constructing queries for Parliamentary Search.'
    @crumb << { label: 'Help', url: help_url }
    @crumb << { label: @page_title, url: nil }

    @markdown_content = MarkdownDocument.new('lib/help.md')
    @headings = @markdown_content.headings
    @alphabetised_headings = @markdown_content.alphabetised_headings
  end

  def aliases
    @page_title = 'Using aliases'
    @description = 'Help using search aliases in Parliamentary Search.'
    @crumb << { label: 'Help', url: help_url }
    @crumb << { label: @page_title, url: nil }

    @markdown_content = MarkdownDocument.new('lib/aliases.md')
    @headings = @markdown_content.headings
    @alphabetised_headings = @markdown_content.alphabetised_headings
  end
end
