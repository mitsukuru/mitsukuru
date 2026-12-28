namespace :security do
  desc '全ユーザーのAPIトークンを再発行する（漏えいが疑われるときに実行。全員がログアウトされる）'
  task rotate_api_tokens: :environment do
    count = 0
    User.find_each do |user|
      user.regenerate_api_token!
      count += 1
    end
    puts "#{count}人のAPIトークンを再発行しました"
  end
end
