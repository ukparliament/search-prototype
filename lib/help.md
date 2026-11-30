Each word of your search query matters and will be used to retrieve the results.

The default operator is AND. For queries of more than two words - for example, a search for _social housing_ - only material where both of these words appear will be returned.

Search is case insensitive. _London_ is the same as _london_ is the same as _LoNDon_.

Words that are commonly used, such as _the_, _a_, _is_, and _for_, are usually ignored. These are referred to as stop words.

Stemming may be applied to your query. For example, _running_ will return results for _running_, _run_, and _runs_.

Your search query may be expanded to include synonyms. For example, a search for _farming_ will be expanded to _farming OR agriculture_ and a search for _social welfare_ will be expanded to _"social welfare" OR "welfare state"_. This is known as query expansion. Query expansion can be disabled by placing square brackets around the search term, for example _[farming]_. [Librarian tools](/meta/librarian-tools) provide a means to show how your query has been expanded.

Punctuation which doesn't form part of the syntax of the query is ignored.

Accented characters are not ignored. For example, searching for _resumé_ will return different results to a search for _resume_.


## Phrases

Text within quotation marks will match phrases; the words entered in the order specified. 

Stemming is applied to phrase searching; the query may not return an exact match of text entered. For example, _"social network"_ may return material containing _"social networks"_ or _"social networking"_. 

Stop words in a quoted phrase are ignored. For example, in a search query containing _"is it legal"_, only the word _legal_ will be searched for.

## Wild cards

### Single character matching

A question mark appearing at the start or end of a word in a query matches any single character.

For example, _?arrier_ will return results for _barrier_, _carrier_, _farrier_, and so on. _mar?_ will return matches including _Mars_, _Mark_, _Marc_, _mare_, and so on.

### Multiple character matching

An asterisk at the start or end of a word in a query matches zero or more sequential characters.

For example, _*land_ will return results for words ending with _land_, such as _England_, _Ireland_, _Scotland_, _Finland_, and so on. _tro*_ will return results for words starting with _tro_, such as _tropical_, _troops_, _trout_, and so on.





## Boolean operators

Boolean search uses operators including NOT, AND and OR to refine search results by excluding, including or broadening the search query to include specific terms. Boolean operators in your query must be in uppercase.

### NOT

The NOT operator excludes the word or phrase appearing immediately after that operator. For example, the query _cats NOT dogs_ returns material containing the word _cats_ whilst excluding any material containing the word.

The minus symbol can be used instead of the NOT operator. For example,
_cats -dogs_.


### AND

If your query consists of more than one word, they are combined using the AND operator, meaning all words must be present in the material returned.


Where consecutive words in your query are listed as a concept in the Commons Library thesaurus, the search engine will look for these words as a phrase. For example, because 'care homes' appears as a concept in the thesaurus, a query for _care homes_ will result in a search for _"care homes"_.

Adding the operator AND between the words in your query will override this, so a search query for _care AND homes_ will result in a search for _care AND homes_, not _"care homes"_.

### OR

To allow matches against any one of several words, you can use the OR operator. For example, _cats OR dogs OR horses_ returns results that contain one, two or all of those words.

## Grouping using Boolean operators

Your query may contain more than one Boolean operator.

The default processing order for search queries containing any combination of NOT, AND or OR, is NOT, then AND, then OR. Parentheses may be used to override the default order.

For example, a search query for _olympics (london OR paris)_ first processes the OR operator in the parentheses, then combines that with the implied AND for _olympics_, resulting in a search for _olympics_ and either or both _London_ or _Paris_.

This query could also be written as _(olympics london) OR (olympics paris)_.

To return results containing either the London Olympics or the Glasgow Commonwealth Games you can use the query: _(olympics London) OR ("commonwealth games" Glasgow)_.

A search query for _diet OR nutrition AND children_ will return all material containing 'diet' and material containing both 'nutrition' and 'children'. Should you wish to return results for 'children and diet' - or 'children and nutrition' - you can construct your query as either: _(diet OR nutrition) AND children_ or _(diet AND children) OR (nutrition AND children)_.

In order to keep each concept self-contained and your overall logic predictable, wrap any parts of the query using OR in parentheses.