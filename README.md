# Page Reader Group Permissions

A Radiant CMS extension that limits which pages a user can edit. A page can belong to a reader group (from the [reader extension](https://github.com/dsatch/radiant-reader-extension)). A Radiant user who is neither an administrator nor a designer can change only the pages belonging to their reader's groups, and the pages below them.

This is the `rails8` branch, for Radiant on Rails 8. The gem is `radiant_page_reader_group_permissions`. The old extension is in `legacy/`, unchanged, at the version the NZFFA and Specialty Timbers NZ sites run (f9809dd).

## What it adds

- **Owning Group** on the page form, for administrators only.
- **A Group column** in the page tree, in grey for groups you aren't in.
- **"Has backend login?"** on a reader's edit page, with a link that makes a Radiant user for them. Their login is their email address.
- **The limit itself**, on adding, editing, moving and deleting pages. A page with no group, and none on any page above it, can be changed only by administrators and designers.

- **The Assets tab**, with the [assets extension](https://github.com/dsatch/radiant-clipped-extension), is hidden from limited users and closed to them. On a page they can edit, they can still upload, attach, insert and detach assets.
- **Copying pages**, with the [page copy extension](https://github.com/dsatch/radiant-page-copy-extension): a limited user can copy the pages they can edit, to under pages they can edit. The copies keep any Radius tags already in them.

- **No Radius tags** for limited users: they can't add, change or remove one in a page part, or preview one. The tags their pages need come from the layout or a page above, such as with `<r:content part="sidebar" inherit="true" />` in the layout. Tags that an administrator or designer has put in a part stay as they are, and the text around them can be changed. Assets they insert are HTML.

It limits changes, not viewing: a limited user still sees the whole page tree. It doesn't open any administrator-only page, such as Readers.

## Installing

    gem "radiant_page_reader_group_permissions", github: "dsatch/radiant-page_reader_group_permissions-extension", branch: "rails8"

Then copy and run its migration. It adds `pages.group_id` unless the old extension already did.

## Changes from the old extension

Needed for the limit to hold on Radiant 8:

- **Moving pages** is covered: a page can be moved only between pages the user can edit. Radiant 8's move and reorder actions are new.
- **The parent in the page form** is checked, on new and saved pages. The old check looked only at the page in the address.
- **Other pages' records** can't be reached through the page form's hidden attributes.
- **Page parts and fields** can't be changed by their own addresses, which Radiant 8 leaves open to any user.

Others:

- **A new login works straight away**, with the reader's own password. The old one had a random password nobody was told. If the reader's password is still in the old site's format, it's copied when they next sign in.
- **A page's group is `page.owning_group`**, where it was `page.group`. That name is the reader extension's, for the group allowed to *see* the page. The column is unchanged.
- **Making a login needs a form**, where any link would do.
- **No "Site Editors" group** is made on installing, nor the unused `groups_users` table.
- **The images limit isn't ported**: it was for the paperclipped extension's image list.

As before, deleting a page deletes the pages below it, whichever groups they belong to.

## Tests

    bundle exec rake

## Acknowledgements

Matt Freels wrote the original, page group permissions. Nikos Dimitrakopoulos, Jim Gay, Andrew vonderLuft, Craig Ambrose, Benny Degezelle, Tim Gossett and Matthew Bass worked on it after that. Rails 8 version by Dean Satchell.
