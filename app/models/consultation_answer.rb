class ConsultationAnswer < ApplicationRecord
  belongs_to :consultation, counter_cache: :answers_count
  belongs_to :user

  validates :body, presence: true, length: { maximum: 5000 }
end
