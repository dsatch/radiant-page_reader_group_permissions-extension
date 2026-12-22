module RadiantPageReaderGroupPermissions
  # A Radiant user for a reader (the old ReaderModelExtensions).
  module BackendLogin
    # The new user, unsaved with its errors if it can't be made, such as
    # when the email address is another user's login or over 40 characters.
    #
    # The old user got a random password nobody was told, so it couldn't be
    # used until the reader changed theirs, which copies it across. Readers
    # and users now share a password format, so the user starts with the
    # reader's. A password still in the old site's format can't be copied:
    # it is at the reader's next sign-in, when it's replaced.
    def self.create(reader)
      password = SecureRandom.base58(32)
      user = ::User.new(name: reader.name, email: reader.email, notes: reader.notes, login: reader.email,
                        password:, password_confirmation: password)
      ::User.transaction do
        if user.save
          reader.update_columns(user_id: user.id)
          user.update_columns(password_digest: reader.crypted_password) if RadiantReader::Passwords.bcrypt?(reader.crypted_password)
        end
      end
      user
    end
  end
end
