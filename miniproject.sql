create database SocialNetwork ;
use SocialNetwork ;

CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    is_deleted BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (user_id) REFERENCES users(user_id) 
);

CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ,
    FOREIGN KEY (user_id) REFERENCES users(user_id) 
);


CREATE TABLE friends (
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    status ENUM('pending','accepted','rejected') DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(user_id, friend_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ,
    FOREIGN KEY (friend_id) REFERENCES users(user_id) ,
    CHECK (user_id != friend_id)
);


CREATE TABLE likes (
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ,
    FOREIGN KEY (post_id) REFERENCES posts(post_id) 
);


INSERT INTO users(username, password, email)
VALUES 
('DuongSo', 'pass123', 'Gnoudmal@example.com'),
('AnhTC', 'pass123', 'anhtc@example.com'),
('carol', 'pass123', 'carol@example.com');

INSERT INTO posts(user_id, content)
VALUES
(1, 'Nộp bài đi các em!'),
(2, 'Nhớ meeting nhé!'),
(3, 'Hôm nay chúng ta học bài 12!');

INSERT INTO likes(user_id, post_id)
VALUES
(2, 1),
(3, 1),
(1, 2);

INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Thầy Dương chất quá!'),
(2, 3, 'Thầy ơi còn cứu được không ạ!'),
(3, 1, 'Thầy ơi, meeting nhưng quên gửi link ạ :(((.');

INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending'),
(2, 3, 'accepted');
-- view này dùng để cung cấp thông tin user cho frontend
-- chỉ select các cột an toàn, không lấy password để tránh rò rỉ dữ liệu nhạy cảm
-- nếu frontend dùng select * từ view này cũng vẫn an toàn vì password không tồn tại trong view
create view view_user_info as
select user_id, username, email, created_at    
from users;
-- view này dùng để thống kê tương tác của bài viết
-- join users để lấy tên người đăng
-- left join likes và comments để vẫn giữ bài viết kể cả khi chưa có tương tác
-- dùng count distinct để tránh bị đếm trùng khi join nhiều bảng
-- where lọc các bài chưa bị xóa mềm
-- group by để gom dữ liệu theo từng bài viết
create view view_post_statistics as
select p.post_id,  p.content, u.username,
    -- đếm số user like khác nhau để tránh trùng khi join
    count(distinct l.user_id)  total_likes,
    -- đếm số comment theo id comment
    count(distinct c.comment_id)  total_comments
from posts p
-- join để biết bài viết thuộc user nào
join users u on p.user_id = u.user_id
-- left join để giữ bài chưa có like
left join likes l on p.post_id = l.post_id
-- left join để giữ bài chưa có comment
left join comments c on p.post_id = c.post_id
-- chỉ lấy bài chưa bị xóa mềm
where p.is_deleted = false
-- gom nhóm theo bài viết
group by p.post_id, p.content, u.username ;
-- procedure này dùng để đăng ký user mới
-- logic: kiểm tra email đã tồn tại chưa trước khi insert
delimiter //
create procedure sp_add_user(
    in p_username varchar(50),
    in p_password varchar(255),
    in p_email varchar(100)
)
begin
    declare total_email int;
    -- đếm xem email đã tồn tại bao nhiêu lần
    select count(*) into total_email
    from users
    where email = p_email;
    -- nếu số lượng lớn hơn 0 nghĩa là email đã tồn tại
    if total_email > 0 then
        set message_text = 'email đã được sử dụng';
    else
        -- nếu chưa có thì thêm user mới
        insert into users(username,password,email)
        values(p_username,p_password,p_email);
    end if;
end //
-- procedure này dùng để tạo bài viết mới
-- sau khi insert sẽ trả về id vừa tạo cho frontend
create procedure sp_create_post(
    in p_user_id int,
    in p_content text,
    out p_new_post_id int
)
begin
    -- insert bài viết mới
    insert into posts(user_id, content)
    values(p_user_id, p_content);
    -- last_insert_id trả về id vừa được auto_increment tạo ra
    set p_new_post_id = last_insert_id();
end //
-- procedure này lấy danh sách bạn bè đã accept
-- dùng limit + offset để phân trang

create procedure sp_get_friends(
    in p_user_id int,
    in p_limit int,
    in p_offset int
)
begin
    select u.username, u.email  
    from friends f
    -- join để lấy thông tin user từ bảng users
    join users u on f.friend_id = u.user_id
    -- chỉ lấy bạn đã accept
    where f.user_id = p_user_id and f.status = 'accepted'
    -- phân trang: lấy số lượng giới hạn và bỏ qua offset bản ghi đầu
    limit p_limit offset p_offset;
end //
-- test view user: đảm bảo không có password
select * from view_user_info;
-- test view thống kê: kiểm tra số like và comment đã được tính đúng
select * from view_post_statistics;
-- test đăng ký user trùng email: sẽ bị lỗi do signal
call sp_add_user('test','123','Gnoudmal@example.com');
-- test tạo bài viết và lấy id mới
set @new_id = 0;
call sp_create_post(1,'bài mới',@new_id);
-- xem id vừa tạo
select @new_id;
-- test lấy danh sách bạn bè phân trang
call sp_get_friends(1,10,0);