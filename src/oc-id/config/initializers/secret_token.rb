# In production the cookbook replaces this file with a link to its
# oc_id.secret_token.rb template, which sets config.secret_key_base from the
# server's secrets. Development and test leave it unset, so Rails generates a
# local secret under tmp/. Nothing here may set a fixed key: it also signs
# password-reset and email-change links.
