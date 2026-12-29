# README

## In-class question (icq) app for peer instruction 

Uses Rails 7.0 with Devise/Google oauth2.  

## Set up

Students need to be seeded as users w/correct email addresses for them to
successfully authenticate.

Admins also need to be seeded.  No signups are allowed.

See `NOTES.md` for some implementation notes.

## Practice bank

Instructors can upload questions for students to practice without a poll: open the course's
question list, choose "Practice bank", and upload a JSON file made by `ruql_to_icq.rb` (from a
RuQL question file). Uploading a file again updates its questions; nothing is deleted. Attempts
are graded but not saved. A practice question stays out of the main question list and the
question report until it is used in a poll, and students can't see it while its poll is open.

A `computed` block in the RuQL file becomes one question with many versions, made when the file is
converted. Students get a random version and can try another; a poll uses the first. The answer can
be a number, text such as `0x1F` (when the formula gives a String), or generated choices.

On the "Practice bank" page, questions can be filtered by tag and deleted several at a time.

## License

Copyright 2019-2023 Joel Sommers. All rights reserved.

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <http://www.gnu.org/licenses/>.
