# GoTTY Docker

브라우저에서 리눅스 터미널을 열 수 있습니다. 탭마다 새 Bash 셸을 쓰거나, tmux로 실행 중인 작업에 다시 접속할 수 있습니다.

[English](../README.md) | [이미지 다운로드](../README.md#download-an-image) | [설정 안내](configuration.md)

## 내 컴퓨터에서 바로 써 보기

Docker를 켜고 아래 명령을 실행하세요. Git, Make, Docker Buildx가 필요합니다. 처음에는 이미지를 내려받고 빌드하느라 시간이 조금 걸립니다.

```sh
git clone https://github.com/hyeonsangjeon/gotty-docker.git
cd gotty-docker
make demo
```

[로컬 터미널](http://127.0.0.1:8989/)을 열고 `Run` 옆의 번호를 확인하세요. 탭을 닫고 10초 뒤에 다시 열어 보세요. 번호는 그대로인데 `Elapsed`에 표시된 시간은 늘어납니다.

![탭을 다시 열어도 같은 작업이 이어지는 읽기 전용 모니터](../assets/demo.gif)

데모는 내 컴퓨터 전체가 아니라 컨테이너 안에서 실행 중인 프로세스를 보여 줍니다. 로그인 없이 볼 수 있고 키보드 입력은 받지 않습니다. **실행한 터미널에서 Ctrl+C**를 누르면 컨테이너가 종료되고 삭제됩니다.

## 직접 명령을 입력하려면

데모를 먼저 종료하고 원하는 명령을 하나만 실행하세요.

| 명령 | 용도 |
| --- | --- |
| `make shell` | 탭마다 새 Bash 셸을 엽니다. |
| `make tmux` | 탭을 닫았다가 다시 열어도 같은 셸에서 작업을 이어 갑니다. |
| `make doctor` | Docker가 켜져 있는지 확인하고 접속할 주소를 보여 줍니다. |

브라우저에서 사용자 이름 `gotty`와 실행한 터미널에 표시된 임시 비밀번호로 로그인하세요. 직접 지정하려면 `GOTTY_USER`와 `GOTTY_PASSWORD`를 설정합니다. `8989` 포트를 이미 쓰고 있다면 `GOTTY_HOST_PORT=9090 make tmux`처럼 바꿀 수 있습니다.

화면 위에 **Read only**가 보이면 출력만 볼 수 있고, **Interactive**가 보이면 입력할 수 있습니다. **Display**에서 글꼴과 테마를 바꿀 수 있습니다.

tmux에 동시에 접속한 사람은 서로의 입력과 출력을 볼 수 있습니다. 브라우저 탭을 닫아도 작업은 이어지지만 컨테이너를 중지하거나 다시 시작하면 작업도 끝납니다.

## 설정을 저장하려면

`.env.example`을 `.env`로 복사하고 `chmod 600 .env`로 접근 권한을 제한하세요. `GOTTY_PASSWORD`를 설정하고, 같은 셸에 다시 접속하려면 `GOTTY_MODE=tmux`를 지정하세요. `docker compose up -d --build`로 실행하고 `docker compose down`으로 종료합니다.

v2부터는 로그인 정보를 설정하지 않으면 입력 가능한 터미널이 시작되지 않습니다. 외부에서 접속할 때는 HTTP로 비밀번호를 보내지 마세요. [HTTPS 설정](configuration.md#behind-a-reverse-proxy)과 [호스트 포트를 열지 않는 구성](AGENT-COCKPIT.md)을 참고하세요.
