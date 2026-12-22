class ShardBotChatMessage < ApplicationRecord
  belongs_to :shard
  belongs_to :user
end
